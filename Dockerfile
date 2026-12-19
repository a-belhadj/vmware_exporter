FROM ghcr.io/astral-sh/uv:0.14.0 AS uv

FROM debian:trixie-slim AS build
# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=uv /uv /bin/uv
# Standalone CPython: distroless debian13 only ships 3.13
ENV UV_PYTHON=3.15 UV_PYTHON_INSTALL_DIR=/python UV_MANAGED_PYTHON=1 UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy
WORKDIR /app
# Drop pip (vendors vulnerable setuptools) and everything a server never loads
# hadolint ignore=DL3003
RUN uv python install \
 && cd /python/cpython-3.15*/ \
 && rm -rf include share lib/python3.15/site-packages/* \
    lib/python3.15/ensurepip lib/python3.15/idlelib lib/python3.15/tkinter lib/python3.15/test \
    lib/python3.15/pydoc_data lib/python3.15/turtledemo lib/python3.15/sqlite3 lib/python3.15/config-* \
    lib/python3.15/lib-dynload/_sqlite3* lib/python3.15/lib-dynload/_tkinter* \
    lib/libpython* lib/pkgconfig lib/tcl* lib/tk* lib/itcl* lib/thread* lib/libtcl* bin/pip*
COPY pyproject.toml uv.lock README.md ./
RUN uv sync --locked --no-dev --no-install-project
COPY vmware_exporter ./vmware_exporter
# Also drop test suites and the Twisted protocols the exporter never imports
RUN uv sync --locked --no-dev --no-editable \
 && find .venv/lib/python3.15/site-packages -type d \( -name test -o -name tests \) -prune -exec rm -rf {} + \
 && rm -rf .venv/lib/python3.15/site-packages/twisted/conch .venv/lib/python3.15/site-packages/twisted/mail \
    .venv/lib/python3.15/site-packages/twisted/words .venv/lib/python3.15/site-packages/twisted/names

FROM gcr.io/distroless/cc-debian13:nonroot
COPY --from=build /python /python
COPY --from=build /app/.venv /app/.venv
ENV PATH=/app/.venv/bin:$PATH PYTHONUNBUFFERED=1
USER 65532
EXPOSE 9272
ENTRYPOINT ["/app/.venv/bin/vmware_exporter"]
