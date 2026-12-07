from __future__ import annotations

import logging
import time
import uuid
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

import httpx
from fastapi import APIRouter, FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.middleware.base import RequestResponseEndpoint
from starlette.responses import Response

from carpal_backend import __version__
from carpal_backend.contracts import (
    DiagnosticProfileResolveRequest,
    DiagnosticProfileResolveResponse,
    ErrorBody,
    ErrorDetail,
    ErrorResponse,
    HealthResponse,
    LiveDataManifestRequest,
    LiveDataManifestResponse,
    Mode06ParseRequest,
    Mode06ParseResponse,
    Mode06ResultStatus,
    ReadinessParseRequest,
    ReadinessParseResponse,
    TroubleCodeParseRequest,
    TroubleCodeParseResponse,
    VehicleDecodeRequest,
    VehicleDecodeResponse,
)
from carpal_backend.diagnostics import parse_mode06, parse_readiness, parse_trouble_codes
from carpal_backend.errors import ServiceError
from carpal_backend.live_data_catalog import packaged_live_data_catalog
from carpal_backend.profiles import DiagnosticProfileRegistry
from carpal_backend.vehicle_identification import VehicleIdentificationService
from carpal_backend.vpic import VINDecodeProvider, VPICConfig, VPICProvider

logger = logging.getLogger("carpal_backend")
logger.setLevel(logging.INFO)


def _safe_validation_location(location: tuple[object, ...]) -> str:
    parts: list[str] = []
    for part in location:
        if part == "body":
            continue
        if isinstance(part, int):
            parts.append(str(part))
        elif isinstance(part, str) and len(part) <= 64 and part.replace("_", "").isalnum():
            parts.append(part)
        else:
            parts.append("field")
    return ".".join(parts)


def _validation_error_message(issues: list[tuple[str, str]]) -> str:
    fields = list(dict.fromkeys(location for location, _ in issues if location))
    if not fields:
        return "The request did not match the API contract."
    summary = ", ".join(fields[:3])
    if len(fields) > 3:
        summary += ", and more"
    return f"The request did not match the API contract. Check: {summary}."


def create_app(provider: VINDecodeProvider | None = None) -> FastAPI:
    # vPIC requires VIN in the URL path, so dependency request logging must stay disabled.
    logging.getLogger("httpx").setLevel(logging.WARNING)
    logging.getLogger("httpcore").setLevel(logging.WARNING)
    registry = DiagnosticProfileRegistry.from_package()

    @asynccontextmanager
    async def lifespan(app: FastAPI) -> AsyncIterator[None]:
        client: httpx.AsyncClient | None = None
        active_provider = provider
        if active_provider is None:
            config = VPICConfig()
            client = httpx.AsyncClient(
                base_url=config.base_url,
                timeout=httpx.Timeout(connect=2, read=5, write=5, pool=2),
                follow_redirects=False,
                headers={"User-Agent": f"CarPal/{__version__}"},
            )
            active_provider = VPICProvider(client=client, config=config)
        app.state.vehicle_identification = VehicleIdentificationService(
            provider=active_provider,
            registry=registry,
        )
        try:
            yield
        finally:
            if client is not None:
                await client.aclose()

    app = FastAPI(
        title="CarPal Backend",
        version=__version__,
        lifespan=lifespan,
    )
    app.include_router(_router())
    _register_error_handlers(app)
    _register_request_logging(app)
    return app


def _router() -> APIRouter:
    router = APIRouter()

    @router.get("/health", response_model=HealthResponse, tags=["operations"])
    async def health() -> HealthResponse:
        return HealthResponse(version=__version__)

    @router.post(
        "/v1/vehicle-identification/decode",
        response_model=VehicleDecodeResponse,
        responses={502: {"model": ErrorResponse}, 503: {"model": ErrorResponse}},
        tags=["vehicle-identification"],
    )
    async def decode_vehicle(
        payload: VehicleDecodeRequest,
        request: Request,
    ) -> VehicleDecodeResponse:
        service: VehicleIdentificationService = request.app.state.vehicle_identification
        return await service.decode(payload)

    @router.post(
        "/v1/diagnostic-profiles/resolve",
        response_model=DiagnosticProfileResolveResponse,
        tags=["diagnostic-profiles"],
    )
    async def resolve_profile(
        payload: DiagnosticProfileResolveRequest,
        request: Request,
    ) -> DiagnosticProfileResolveResponse:
        service: VehicleIdentificationService = request.app.state.vehicle_identification
        return service.resolve(payload)

    @router.post(
        "/v1/diagnostics/trouble-codes/parse",
        response_model=TroubleCodeParseResponse,
        responses={422: {"model": ErrorResponse}},
        tags=["diagnostics"],
    )
    async def parse_diagnostic_trouble_codes(
        payload: TroubleCodeParseRequest,
        request: Request,
    ) -> TroubleCodeParseResponse:
        logger.info(
            "diagnostic_received request_id=%s capability=trouble_codes "
            "confirmed_chars=%d pending_chars=%d permanent_chars=%d",
            _request_id(request),
            len(payload.responses.confirmed),
            len(payload.responses.pending),
            len(payload.responses.permanent),
        )
        result = parse_trouble_codes(
            confirmed=payload.responses.confirmed,
            pending=payload.responses.pending,
            permanent=payload.responses.permanent,
        )
        logger.info(
            "diagnostic_parsed request_id=%s capability=trouble_codes codes=%d catalog_version=%s",
            _request_id(request),
            len(result.codes),
            result.catalog_version,
        )
        return result

    @router.post(
        "/v1/diagnostics/readiness/parse",
        response_model=ReadinessParseResponse,
        responses={422: {"model": ErrorResponse}},
        tags=["diagnostics"],
    )
    async def parse_emissions_readiness(
        payload: ReadinessParseRequest,
        request: Request,
    ) -> ReadinessParseResponse:
        logger.info(
            "diagnostic_received request_id=%s capability=readiness response_chars=%d",
            _request_id(request),
            len(payload.response),
        )
        result = parse_readiness(payload.response)
        logger.info(
            "diagnostic_parsed request_id=%s capability=readiness mil_on=%s "
            "dtc_count=%d monitors=%d",
            _request_id(request),
            result.is_mil_on,
            result.confirmed_dtc_count,
            len(result.monitors),
        )
        return result

    @router.post(
        "/v1/diagnostics/live-data/manifest",
        response_model=LiveDataManifestResponse,
        responses={422: {"model": ErrorResponse}},
        tags=["diagnostics"],
    )
    async def establish_live_data_manifest(
        payload: LiveDataManifestRequest,
        request: Request,
    ) -> LiveDataManifestResponse:
        logger.info(
            "diagnostic_received request_id=%s capability=live_data_manifest "
            "supported_pids=%d supported_transforms=%d profile_id=%s profile_version=%s",
            _request_id(request),
            len(payload.supported_pids),
            len(payload.supported_transforms),
            payload.profile_id or "none",
            payload.profile_version or "none",
        )
        result = packaged_live_data_catalog().manifest(payload)
        logger.info(
            "diagnostic_manifest_established request_id=%s manifest_id=%s "
            "signals=%d limitations=%d catalog_version=%s",
            _request_id(request),
            result.manifest_id,
            len(result.signals),
            len(result.limitations),
            result.catalog_version,
        )
        return result

    @router.post(
        "/v1/diagnostics/mode-06/parse",
        response_model=Mode06ParseResponse,
        responses={422: {"model": ErrorResponse}},
        tags=["diagnostics"],
    )
    async def parse_ecu_monitor_results(
        payload: Mode06ParseRequest,
        request: Request,
    ) -> Mode06ParseResponse:
        logger.info(
            "diagnostic_received request_id=%s capability=mode_06 response_chars=%d "
            "profile_id=%s profile_version=%s",
            _request_id(request),
            len(payload.response),
            payload.profile_id or "none",
            payload.profile_version or "none",
        )
        result = parse_mode06(payload.response, profile_id=payload.profile_id)
        statuses = [item.status for item in result.results]
        logger.info(
            "diagnostic_parsed request_id=%s capability=mode_06 results=%d "
            "passed=%d failed=%d uninterpreted=%d catalog_version=%s",
            _request_id(request),
            len(result.results),
            statuses.count(Mode06ResultStatus.PASS),
            statuses.count(Mode06ResultStatus.FAIL),
            statuses.count(Mode06ResultStatus.UNINTERPRETED),
            result.catalog_version,
        )
        return result

    return router


def _register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(ServiceError)
    async def service_error_handler(request: Request, error: ServiceError) -> JSONResponse:
        logger.warning(
            "request_rejected request_id=%s path=%s status=%d error_code=%s retryable=%s",
            _request_id(request),
            request.url.path,
            error.status_code,
            error.code,
            error.retryable,
        )
        payload = ErrorResponse(
            error=ErrorBody(
                code=error.code,
                message=error.message,
                retryable=error.retryable,
                details=[ErrorDetail.model_validate(detail) for detail in error.details],
            )
        )
        return JSONResponse(status_code=error.status_code, content=payload.model_dump(mode="json"))

    @app.exception_handler(RequestValidationError)
    async def validation_error_handler(
        request: Request,
        error: RequestValidationError,
    ) -> JSONResponse:
        issues = [
            (
                _safe_validation_location(tuple(item.get("loc", ()))),
                str(item.get("type", "validation_error")),
            )
            for item in error.errors()
        ]
        logger.warning(
            "request_rejected request_id=%s path=%s status=422 "
            "error_code=REQUEST_INVALID details=%d fields=%s",
            _request_id(request),
            request.url.path,
            len(issues),
            ",".join(f"{location}:{error_type}" for location, error_type in issues),
        )
        details = [
            ErrorDetail(
                location=list(item.get("loc", ())),
                message=str(item.get("msg", "Invalid value")),
                type=str(item.get("type", "validation_error")),
            )
            for item in error.errors()
        ]
        payload = ErrorResponse(
            error=ErrorBody(
                code="REQUEST_INVALID",
                message=_validation_error_message(issues),
                retryable=False,
                details=details,
            )
        )
        return JSONResponse(status_code=422, content=payload.model_dump(mode="json"))


def _register_request_logging(app: FastAPI) -> None:
    @app.middleware("http")
    async def log_request(
        request: Request,
        call_next: RequestResponseEndpoint,
    ) -> Response:
        request.state.request_id = uuid.uuid4().hex[:12]
        started_at = time.perf_counter()
        logger.info(
            "request_started request_id=%s method=%s path=%s",
            _request_id(request),
            request.method,
            request.url.path,
        )
        try:
            response = await call_next(request)
        except Exception:
            logger.exception(
                "request_failed request_id=%s method=%s path=%s duration_ms=%.1f",
                _request_id(request),
                request.method,
                request.url.path,
                (time.perf_counter() - started_at) * 1_000,
            )
            raise
        response.headers["X-Request-ID"] = _request_id(request)
        logger.info(
            "request_completed request_id=%s method=%s path=%s status=%s duration_ms=%.1f",
            _request_id(request),
            request.method,
            request.url.path,
            response.status_code,
            (time.perf_counter() - started_at) * 1_000,
        )
        return response


def _request_id(request: Request) -> str:
    return str(getattr(request.state, "request_id", "unassigned"))


app = create_app()
