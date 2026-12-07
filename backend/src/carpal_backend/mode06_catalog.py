from __future__ import annotations

from functools import lru_cache
from importlib.resources import files
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator


class CatalogModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


class Mode06CatalogEntry(CatalogModel):
    monitor_id: str = Field(pattern=r"^[0-9A-F]{2}$")
    test_id: str = Field(pattern=r"^[0-9A-F]{2}$")
    unit_and_scaling_id: str = Field(pattern=r"^[0-9A-F]{2}$")
    name: str
    unit: str
    scale: float
    offset: float = 0
    profile_ids: list[str] = Field(default_factory=list, min_length=1)


class Mode06CatalogFile(CatalogModel):
    schema_version: Literal["1"]
    catalog_version: str = Field(pattern=r"^[0-9]+\.[0-9]+\.[0-9]+$")
    entries: list[Mode06CatalogEntry]

    @model_validator(mode="after")
    def entries_are_unique_within_profile(self) -> Mode06CatalogFile:
        keys = [
            (profile, entry.monitor_id, entry.test_id, entry.unit_and_scaling_id)
            for entry in self.entries
            for profile in entry.profile_ids
        ]
        if len(keys) != len(set(keys)):
            raise ValueError("Mode 06 entries must be unique within each profile")
        return self


class Mode06Catalog:
    def __init__(self, data: Mode06CatalogFile) -> None:
        self.version = data.catalog_version
        self._entries = data.entries

    @classmethod
    def from_package(cls) -> Mode06Catalog:
        resource = files("carpal_backend.data").joinpath("mode06_catalog.json")
        return cls(Mode06CatalogFile.model_validate_json(resource.read_text(encoding="utf-8")))

    def find(
        self,
        profile_id: str | None,
        monitor_id: str,
        test_id: str,
        unit_and_scaling_id: str,
    ) -> Mode06CatalogEntry | None:
        return next(
            (
                entry
                for entry in self._entries
                if profile_id in entry.profile_ids
                and entry.monitor_id == monitor_id
                and entry.test_id == test_id
                and entry.unit_and_scaling_id == unit_and_scaling_id
            ),
            None,
        )


@lru_cache(maxsize=1)
def packaged_mode06_catalog() -> Mode06Catalog:
    return Mode06Catalog.from_package()
