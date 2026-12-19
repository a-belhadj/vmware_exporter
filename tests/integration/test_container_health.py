# Uses the docker CLI: the distroless image has no shell to probe from inside.
import subprocess
import time

import pytest
import requests

IMAGE = 'vmware_exporter:test'


def docker(*args):
    return subprocess.run(['docker', *args], check=True, capture_output=True, text=True).stdout.strip()


@pytest.fixture(scope='module')
def url():
    docker('build', '-t', IMAGE, '.')
    container = docker('run', '-d', '-p', '127.0.0.1::9272', '-e', 'VSPHERE_USER=user', IMAGE)
    try:
        base = 'http://' + docker('port', container, '9272/tcp').splitlines()[0]
        for _ in range(60):
            try:
                requests.get(base + '/healthz', timeout=1)
                break
            except requests.ConnectionError:
                time.sleep(0.5)
        yield base
    finally:
        docker('rm', '-f', container)


def test_container_starts(url):
    assert requests.get(url + '/healthz', timeout=5).status_code == 200


def test_container_404(url):
    assert requests.get(url + '/meetrics', timeout=5).status_code == 404


def test_container_refuses_unlisted_target(url):
    assert requests.get(url + '/metrics?target=example.com', timeout=5).status_code == 403
