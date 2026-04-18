import json
import time
from collections import defaultdict
from typing import Any, Mapping
from urllib.parse import urljoin, urlparse

import httpx

from app.core.config import settings
from app.services.music_providers.base import MusicGenerationResult, MusicProvider


class AceStepMusicProvider(MusicProvider):
    name = "acestep"

    def __init__(self) -> None:
        self.base_url = settings.acestep_api_url.rstrip("/")
        self.api_key = settings.acestep_api_key
        self.model = settings.acestep_model
        self.audio_format = settings.acestep_audio_format
        self.thinking = settings.acestep_thinking_mode
        self.prompt_template = settings.acestep_prompt_template
        self.poll_interval = max(0.5, settings.acestep_poll_interval)
        self.max_attempts = max(1, settings.acestep_poll_attempts)
        self.request_timeout = max(30.0, settings.acestep_http_timeout)
        self.http_retry_attempts = max(1, settings.acestep_http_retry_attempts)
        self.http_retry_backoff_seconds = max(
            0.1, settings.acestep_http_retry_backoff_seconds
        )
        self.batch_size = max(1, settings.acestep_batch_size)
        self.session = httpx.Client(timeout=self.request_timeout)
        self.default_headers = {"Content-Type": "application/json"}
        if self.api_key:
            self.default_headers["Authorization"] = f"Bearer {self.api_key}"

    def generate(
        self,
        task_id: str,
        prompt: str,
        metadata: Mapping[str, Any] | None = None,
    ) -> MusicGenerationResult:
        metadata = dict(metadata or {})
        prompt_text = self._render_prompt(prompt, metadata)
        payload = self._build_release_payload(prompt_text, metadata)
        try:
            release_data = self._post("/release_task", payload)
        except RuntimeError as error:
            return MusicGenerationResult(status="failed", error_message=str(error))

        remote_task_id = release_data.get("task_id")
        if not remote_task_id:
            return MusicGenerationResult(
                status="failed",
                error_message="ACE-Step did not return a task_id",
            )

        if release_data.get("status") == "failed":
            reason = release_data.get("error") or "task rejected"
            return MusicGenerationResult(status="failed", error_message=reason)

        result = self._poll_task(remote_task_id)
        return result

    def _render_prompt(self, base_prompt: str, metadata: Mapping[str, Any]) -> str:
        metadata_with_defaults = defaultdict(str)
        metadata_with_defaults.update(metadata)
        metadata_with_defaults["prompt"] = base_prompt
        metadata_with_defaults["mode"] = metadata.get("mode", "activity")
        metadata_with_defaults["mood"] = metadata.get("mood", "focused")
        metadata_with_defaults["bpm"] = metadata.get("bpm", 120)
        metadata_with_defaults["duration_seconds"] = metadata.get("duration_seconds", 120)
        metadata_with_defaults["instrumental"] = (
            str(metadata.get("instrumental", True)).lower()
        )
        metadata_with_defaults["instrumental_desc"] = (
            "instrumental" if metadata.get("instrumental", True) else "with vocals"
        )
        try:
            rendered = self.prompt_template.format_map(metadata_with_defaults)
        except Exception:
            rendered = base_prompt
        return rendered

    def _build_release_payload(
        self, prompt_text: str, metadata: Mapping[str, Any]
    ) -> dict:
        payload = {
            "prompt": prompt_text,
            "thinking": self.thinking,
            "model": self.model,
            "audio_format": self.audio_format,
            "use_format": True,
            "use_cot_caption": True,
            "use_cot_language": True,
            "bpm": metadata.get("bpm"),
            "audio_duration": metadata.get("duration_seconds"),
            "sample_query": metadata.get("mode"),
            "lyrics": metadata.get("prompt") or metadata.get("mood"),
            "batch_size": self.batch_size,
        }
        return {k: v for k, v in payload.items() if v is not None}

    def _poll_task(self, task_id: str) -> MusicGenerationResult:
        attempts = 0
        while attempts < self.max_attempts:
            attempts += 1
            try:
                response = self._post("/query_result", {"task_id_list": [task_id]})
            except RuntimeError as error:
                if self._is_transient_error(error):
                    time.sleep(self.poll_interval)
                    continue
                return MusicGenerationResult(status="failed", error_message=str(error))

            if not isinstance(response, list):
                time.sleep(self.poll_interval)
                continue

            entry = response[0] if response else None
            if not entry:
                time.sleep(self.poll_interval)
                continue

            status_code = entry.get("status")
            if status_code == 1:
                stream_url = self._extract_stream_url(entry)
                return MusicGenerationResult(status="completed", stream_url=stream_url)
            if status_code == 2:
                return MusicGenerationResult(
                    status="failed",
                    error_message=entry.get("error") or "ACE-Step reported failure",
                )

            time.sleep(self.poll_interval)

        return MusicGenerationResult(
            status="failed",
            error_message="generation timed out waiting for ACE-Step",
        )

    def _extract_stream_url(self, entry: Mapping[str, Any]) -> str | None:
        result_raw = entry.get("result") or "[]"
        try:
            tracks = json.loads(result_raw)
        except json.JSONDecodeError:
            return None

        for item in tracks:
            stream_path = item.get("file")
            if stream_path:
                if not stream_path.startswith("/"):
                    stream_path = f"/{stream_path}"
                url = urljoin(self.base_url + "/", stream_path.lstrip("/"))
                return self._override_host(url)
        return None

    def _override_host(self, stream_url: str) -> str:
        override = settings.acestep_stream_host_override
        if not override:
            return stream_url
        try:
            parsed = urlparse(stream_url)
        except ValueError:
            return stream_url
        host = override
        if ":" in override:
            host, port = override.split(":", 1)
        else:
            port = parsed.port
        return parsed._replace(netloc=f"{host}:{port}" if port else host).geturl()

    def _post(self, path: str, payload: dict) -> Any:
        url = f"{self.base_url}{path}"
        last_error: Exception | None = None
        for attempt in range(1, self.http_retry_attempts + 1):
            try:
                response = self.session.post(
                    url,
                    headers=self.default_headers,
                    json=payload,
                    timeout=self.request_timeout,
                )
            except httpx.HTTPError as error:
                last_error = error
                if self._should_retry_http_error(error) and attempt < self.http_retry_attempts:
                    time.sleep(self.http_retry_backoff_seconds * attempt)
                    continue
                raise RuntimeError(f"ACE-Step request failed: {error}") from error

            if response.status_code >= 500 and attempt < self.http_retry_attempts:
                time.sleep(self.http_retry_backoff_seconds * attempt)
                continue

            if response.status_code != 200:
                raise RuntimeError(
                    f"ACE-Step API error {response.status_code}: {response.text}"
                )
            body = response.json()
            if body.get("code") != 200:
                raise RuntimeError(body.get("error") or "ACE-Step responded with a failure code")
            data = body.get("data")
            if data is None:
                raise RuntimeError("ACE-Step returned no data")
            return data

        if last_error is not None:
            raise RuntimeError(f"ACE-Step request failed: {last_error}") from last_error
        raise RuntimeError("ACE-Step request failed without a response")

    @staticmethod
    def _should_retry_http_error(error: httpx.HTTPError) -> bool:
        return isinstance(
            error,
            (
                httpx.TimeoutException,
                httpx.NetworkError,
                httpx.RemoteProtocolError,
            ),
        )

    @staticmethod
    def _is_transient_error(error: RuntimeError) -> bool:
        message = str(error).lower()
        transient_signals = (
            "timed out",
            "timeout",
            "connection refused",
            "connecterror",
            "network",
            "tempor",
            "remoteprotocolerror",
            "502",
            "503",
            "504",
        )
        return any(signal in message for signal in transient_signals)
