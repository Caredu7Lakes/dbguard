"""Execucao de processos externos com mascaramento de segredos no log."""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
from dataclasses import dataclass, field


class CommandError(RuntimeError):
    """Comando externo terminou com codigo diferente de zero."""

    def __init__(self, display: str, returncode: int, output: str = "") -> None:
        super().__init__(f"comando falhou ({returncode}): {display}\n{output}".rstrip())
        self.returncode = returncode
        self.output = output


@dataclass
class Result:
    returncode: int
    stdout: str = ""
    stderr: str = ""


@dataclass
class Runner:
    """Executa comandos sem shell (lista de argumentos) e mascara segredos no log."""

    secrets: set[str] = field(default_factory=set)
    verbose: bool = True

    def add_secret(self, value: str | None) -> None:
        if value and len(value) >= 4:
            self.secrets.add(value)

    def mask(self, text: str) -> str:
        for secret in sorted(self.secrets, key=len, reverse=True):
            text = text.replace(secret, "***")
        return text

    def which(self, program: str) -> str | None:
        return shutil.which(program)

    def run(
        self,
        args: list[str],
        *,
        cwd: str | None = None,
        env: dict[str, str] | None = None,
        check: bool = True,
        capture: bool = False,
        input_text: str | None = None,
    ) -> Result:
        display = self.mask(" ".join(args))
        if self.verbose:
            print(f"$ {display}", file=sys.stderr, flush=True)
        full_env = {**os.environ, **(env or {})}
        proc = subprocess.run(
            args,
            cwd=cwd,
            env=full_env,
            text=True,
            encoding="utf-8",  # independe da pagina de codigo do Windows (cp1252)
            errors="replace",
            input=input_text,
            capture_output=capture,
            check=False,
        )
        result = Result(proc.returncode, proc.stdout or "", proc.stderr or "")
        if check and proc.returncode != 0:
            raise CommandError(display, proc.returncode, self.mask(result.stderr or result.stdout))
        return result
