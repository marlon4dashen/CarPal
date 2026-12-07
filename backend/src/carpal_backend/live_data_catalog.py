from __future__ import annotations

import hashlib
import json
from functools import lru_cache
from importlib.resources import files
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from carpal_backend.contracts import (
    LiveDataManifestRequest,
    LiveDataManifestResponse,
    LiveDataSignalDefinition,
    LiveDataTransform,
)


class CatalogModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


class LiveDataCatalogEntry(CatalogModel):
    id: str = Field(pattern=r"^[a-z][A-Za-z0-9]*$")
    pid: str = Field(pattern=r"^[0-9A-F]{2}$")
    name: str
    unit: str
    byte_count: int = Field(ge=1, le=4)
    transform: LiveDataTransform
    precision: int = Field(ge=0, le=3)
    poll_interval_ms: int = Field(ge=100, le=10_000)
    profile_ids: list[str] = Field(default_factory=list)


class LiveDataCatalogFile(CatalogModel):
    schema_version: Literal["1"]
    catalog_version: str = Field(pattern=r"^[0-9]+\.[0-9]+\.[0-9]+$")
    entries: list[LiveDataCatalogEntry]

    @model_validator(mode="after")
    def entries_are_unique(self) -> LiveDataCatalogFile:
        ids = [entry.id for entry in self.entries]
        if len(ids) != len(set(ids)):
            raise ValueError("Live-data signal IDs must be unique")
        return self


class LiveDataCatalog:
    def __init__(self, data: LiveDataCatalogFile) -> None:
        self.version = data.catalog_version
        self.entries = data.entries

    @classmethod
    def from_package(cls) -> LiveDataCatalog:
        resource = files("carpal_backend.data").joinpath("live_data_catalog.json")
        return cls(LiveDataCatalogFile.model_validate_json(resource.read_text(encoding="utf-8")))

    def manifest(self, request: LiveDataManifestRequest) -> LiveDataManifestResponse:
        vehicle_pids = set(request.supported_pids)
        client_transforms = set(request.supported_transforms)
        selected = [
            entry
            for entry in self.entries
            if entry.pid in vehicle_pids
            and entry.transform.kind in client_transforms
            and (not entry.profile_ids or request.profile_id in entry.profile_ids)
        ]
        signals = [
            LiveDataSignalDefinition(
                id=entry.id,
                mode=1,
                pid=entry.pid,
                command=f"01{entry.pid}",
                name=entry.name,
                unit=entry.unit,
                byte_count=entry.byte_count,
                transform=entry.transform,
                precision=entry.precision,
                poll_interval_ms=entry.poll_interval_ms,
            )
            for entry in selected
        ]
        identity = json.dumps(
            {
                "catalog": self.version,
                "profile_id": request.profile_id,
                "profile_version": request.profile_version,
                "signals": [signal.id for signal in signals],
            },
            sort_keys=True,
            separators=(",", ":"),
        )
        limitations: list[str] = []
        if not signals:
            limitations.append(
                "No vehicle-reported PIDs matched the active catalog and client decoder."
            )
        return LiveDataManifestResponse(
            manifest_id=hashlib.sha256(identity.encode()).hexdigest()[:16],
            catalog_version=self.version,
            profile_id=request.profile_id,
            profile_version=request.profile_version,
            signals=signals,
            limitations=limitations,
        )


@lru_cache(maxsize=1)
def packaged_live_data_catalog() -> LiveDataCatalog:
    return LiveDataCatalog.from_package()
