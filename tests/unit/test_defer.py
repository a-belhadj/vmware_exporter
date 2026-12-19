import pytest_twisted
from twisted.internet import defer

from vmware_exporter.defer import parallelize


@pytest_twisted.inlineCallbacks
def test_parallelize_waits_for_all_branches_and_consumes_errors():
    first, second = defer.Deferred(), defer.Deferred()
    result = parallelize(first, second)
    failures = []
    result.addErrback(failures.append)

    first.errback(ValueError('first'))
    assert not failures
    second.errback(ValueError('second'))

    assert failures[0].check(defer.FirstError)
    assert str(failures[0].value.subFailure.value) == 'first'
    # consumed: nothing left to be logged as "Unhandled error in Deferred"
    assert (yield first) is None
    assert (yield second) is None
