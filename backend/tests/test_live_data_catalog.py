from carpal_backend.contracts import LiveDataManifestRequest, LiveDataTransformKind
from carpal_backend.live_data_catalog import packaged_live_data_catalog


def test_manifest_intersects_vehicle_pids_catalog_and_client_decoder() -> None:
    request = LiveDataManifestRequest(
        supported_pids=["0c", "0D", "FF"],
        supported_transforms=[LiveDataTransformKind.UNSIGNED_16_BE],
    )

    manifest = packaged_live_data_catalog().manifest(request)

    assert manifest.catalog_version == "1.0.0"
    assert [signal.id for signal in manifest.signals] == ["engineRPM"]
    assert manifest.signals[0].command == "010C"
    assert manifest.signals[0].transform.kind is LiveDataTransformKind.UNSIGNED_16_BE


def test_equivalent_manifest_requests_have_stable_identity() -> None:
    request = LiveDataManifestRequest(
        supported_pids=["0C"],
        supported_transforms=[LiveDataTransformKind.UNSIGNED_16_BE],
    )

    first = packaged_live_data_catalog().manifest(request)
    second = packaged_live_data_catalog().manifest(request)

    assert first.manifest_id == second.manifest_id
