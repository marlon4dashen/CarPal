from __future__ import annotations

import asyncio
import logging
from typing import Any

import httpx
import pytest
from conftest import SYNTHETIC_VIN, FakeVINProvider

from carpal_backend.main import create_app
from carpal_backend.vpic import VINProviderUnavailableError


def test_health() -> None:
    response = _request(FakeVINProvider({}), "GET", "/health")

    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_decode_normalizes_identity_and_resolves_profile(
    vpic_values: dict[str, Any],
    decode_payload: dict[str, Any],
) -> None:
    provider = FakeVINProvider(vpic_values)
    response = _request(
        provider,
        "POST",
        "/v1/vehicle-identification/decode",
        decode_payload,
    )

    assert response.status_code == 200
    body = response.json()
    assert provider.calls == [(SYNTHETIC_VIN, 2020)]
    assert body["candidate"]["model"] == {
        "value": "NX 300",
        "source": "VIN_DECODER",
        "requires_confirmation": False,
    }
    assert body["candidate"]["vin"]["source"] == "OBD"
    assert body["candidate"]["model_year"]["source"] == "USER"
    assert body["eligibility"]["profile_id"] == "lexus-nx300-2020-na"
    assert body["eligibility"]["health_scan"] == "supported"


def test_partial_decode_preserves_unknown_values(
    decode_payload: dict[str, Any],
) -> None:
    values = {"VIN": SYNTHETIC_VIN, "ModelYear": "2020", "Make": "LEXUS"}
    response = _request(
        FakeVINProvider(values),
        "POST",
        "/v1/vehicle-identification/decode",
        decode_payload,
    )

    assert response.status_code == 200
    body = response.json()
    assert body["candidate"]["model"]["value"] is None
    assert body["candidate"]["model"]["requires_confirmation"] is True
    assert body["eligibility"]["health_scan"] == "unsupported"
    assert any("requires confirmation" in warning for warning in body["decode_warnings"])


def test_invalid_request_does_not_echo_vin(decode_payload: dict[str, Any]) -> None:
    invalid_vin = "INVALID-VIN-SECRET"
    decode_payload["vin"] = invalid_vin
    response = _request(
        FakeVINProvider({}),
        "POST",
        "/v1/vehicle-identification/decode",
        decode_payload,
    )

    assert response.status_code == 422
    assert response.json()["error"]["code"] == "REQUEST_INVALID"
    assert "Check: vin" in response.json()["error"]["message"]
    assert invalid_vin not in response.text


def test_decode_recovers_nx_badge_when_vpic_series_is_a_chassis_code(
    vpic_values: dict[str, Any],
    decode_payload: dict[str, Any],
) -> None:
    vpic_values["Model"] = "NX"
    vpic_values["Series"] = "AGZ15L-AWTLTA / AYZ15L-AWXLBA"
    vpic_values["EngineModel"] = "8AR-FTS"
    response = _request(
        FakeVINProvider(vpic_values),
        "POST",
        "/v1/vehicle-identification/decode",
        decode_payload,
    )

    assert response.status_code == 200
    body = response.json()
    assert body["candidate"]["model"]["value"] == "NX 300"
    assert body["eligibility"]["profile_id"] == "lexus-nx300-2020-na"
    assert body["eligibility"]["health_scan"] == "supported"


def test_provider_unavailable_returns_retryable_error(
    decode_payload: dict[str, Any],
) -> None:
    class UnavailableProvider:
        async def decode(self, vin: str, model_year: int) -> Any:
            raise VINProviderUnavailableError

    response = _request(
        UnavailableProvider(),
        "POST",
        "/v1/vehicle-identification/decode",
        decode_payload,
    )

    assert response.status_code == 503
    assert response.json()["error"] == {
        "code": "VIN_PROVIDER_UNAVAILABLE",
        "message": "Vehicle identification is temporarily unavailable.",
        "retryable": True,
        "details": [],
    }
    assert SYNTHETIC_VIN not in response.text


def test_profile_can_be_resolved_after_user_correction(
    vpic_values: dict[str, Any],
    decode_payload: dict[str, Any],
) -> None:
    provider = FakeVINProvider(vpic_values)
    decoded = _request(
        provider,
        "POST",
        "/v1/vehicle-identification/decode",
        decode_payload,
    ).json()
    decoded["candidate"]["engine_model"] = {
        "value": "8AR-FTS",
        "source": "USER",
        "requires_confirmation": False,
    }
    response = _request(
        provider,
        "POST",
        "/v1/diagnostic-profiles/resolve",
        {
            "schema_version": "1",
            "identity": decoded["candidate"],
            "obd_identity": decode_payload["obd_identity"],
            "adapter": decode_payload["adapter"],
        },
    )

    assert response.status_code == 200
    assert response.json()["eligibility"]["health_scan"] == "supported"


def test_trouble_code_parsing_endpoint_returns_normalized_evidence() -> None:
    response = _request(
        FakeVINProvider({}),
        "POST",
        "/v1/diagnostics/trouble-codes/parse",
        {
            "schema_version": "1",
            "responses": {
                "confirmed": "43 01 71",
                "pending": "NO DATA",
                "permanent": "4A 04 20",
            },
        },
    )

    assert response.status_code == 200
    assert response.json()["catalog_version"] == "1.0.0"
    assert response.json()["codes"] == [
        {
            "code": "P0171",
            "summary": "System too lean (bank 1)",
            "state": "confirmed",
        },
        {
            "code": "P0420",
            "summary": "Catalyst system efficiency below threshold (bank 1)",
            "state": "permanent",
        },
    ]


def test_diagnostic_console_logs_are_correlated_and_exclude_raw_evidence(
    caplog: pytest.LogCaptureFixture,
) -> None:
    caplog.set_level(logging.INFO, logger="carpal_backend")
    raw_response = "43 01 71"

    response = _request(
        FakeVINProvider({}),
        "POST",
        "/v1/diagnostics/trouble-codes/parse",
        {
            "schema_version": "1",
            "responses": {
                "confirmed": raw_response,
                "pending": "NO DATA",
                "permanent": "NO DATA",
            },
        },
    )

    request_id = response.headers["X-Request-ID"]
    assert f"request_id={request_id}" in caplog.text
    assert "capability=trouble_codes" in caplog.text
    assert "codes=1" in caplog.text
    assert raw_response not in caplog.text


def test_readiness_parsing_endpoint_returns_normalized_monitors() -> None:
    response = _request(
        FakeVINProvider({}),
        "POST",
        "/v1/diagnostics/readiness/parse",
        {"schema_version": "1", "response": "41 01 00 E0 84 00"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["is_mil_on"] is False
    assert body["ignition_type"] == "spark"
    assert len(body["monitors"]) == 5


def test_malformed_diagnostic_response_uses_typed_error_envelope() -> None:
    response = _request(
        FakeVINProvider({}),
        "POST",
        "/v1/diagnostics/readiness/parse",
        {"schema_version": "1", "response": "OK"},
    )

    assert response.status_code == 422
    assert response.json()["error"]["code"] == "DIAGNOSTIC_RESPONSE_INVALID"


def test_live_data_manifest_endpoint_returns_only_supported_safe_signals() -> None:
    response = _request(
        FakeVINProvider({}),
        "POST",
        "/v1/diagnostics/live-data/manifest",
        {
            "schema_version": "1",
            "purpose": "standalone_live_data",
            "supported_pids": ["0C", "42"],
            "supported_transforms": ["unsigned_16_be"],
        },
    )

    assert response.status_code == 200
    assert [item["id"] for item in response.json()["signals"]] == [
        "engineRPM",
        "controlModuleVoltage",
    ]


def test_mode06_endpoint_preserves_unknown_result_without_diagnosing_it() -> None:
    response = _request(
        FakeVINProvider({}),
        "POST",
        "/v1/diagnostics/mode-06/parse",
        {"schema_version": "1", "response": "46 A2 0B 7F 00 18 00 0A 00 32"},
    )

    assert response.status_code == 200
    result = response.json()["results"][0]
    assert result["status"] == "uninterpreted"
    assert result["value"] is None


def _request(
    provider: Any,
    method: str,
    path: str,
    payload: dict[str, Any] | None = None,
) -> httpx.Response:
    async def run() -> httpx.Response:
        app = create_app(provider)
        async with app.router.lifespan_context(app):
            transport = httpx.ASGITransport(app=app, raise_app_exceptions=False)
            async with httpx.AsyncClient(
                transport=transport,
                base_url="https://carpal.test",
            ) as client:
                return await client.request(method, path, json=payload)

    return asyncio.run(run())
