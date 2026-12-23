"""Inspect native CarPal-Fuel.json offline. Never bridge discarded or missing readings."""
import argparse
import json
from collections import Counter
from math import isclose
from pathlib import Path


def replay(report):
    samples = report['samples']
    if report['retentionStride'] != 1 or len(samples) != report['recordedFrames']:
        return None
    seconds = km = litres = 0.0
    for a, b in zip(samples, samples[1:]):
        dt = b['elapsedSeconds'] - a['elapsedSeconds']
        if not 0 < dt <= 10 or a['segment'] != b['segment']:
            continue
        if any(row.get('outcome') != 'received'
               or not 0 <= row.get('flowDelaySeconds', -1) <= 1
               or not 0 <= row.get('raw019D', -1) < 65535
               or not 0 <= row.get('speedKmh', -1) <= 255
               or not (row.get('raw0151') == 1 or
                       ('raw0151' not in row and row.get('profileGasoline')))
               for row in (a, b)):
            continue
        seconds += dt
        km += (a['speedKmh'] + b['speedKmh']) * dt / 7200
        litres += (a['raw019D'] + b['raw019D']) * 0.02 * dt / (2 * 730)
    return seconds, km, litres


def review(report):
    if report.get('schemaVersion') != 1:
        raise ValueError('Expected a schema 1 native fuel export.')
    print('Simulation' if report['simulated'] else 'Recorded drive')
    print('Fuel source', report.get('source', 'unavailable'))
    print('Retained frames', len(report['samples']), 'of', report['recordedFrames'])
    print('019D outcomes', dict(Counter(r['outcome'] for r in report['samples'] if 'outcome' in r)))
    if 'litres' not in report:
        print('No integrated fuel total.')
        return
    print('Partial coverage' if report['partial'] else 'Complete coverage',
          round(report['coveredSeconds'], 2), 's over', round(report['coveredKm'], 3), 'km')
    print('Recorded estimate', round(report['litres'], 4), 'L')
    if report.get('source') != '019D':
        return
    result = replay(report)
    if result is None:
        print('Chart history reduced. Retained readings cannot reproduce the original total.')
        return
    for key, value in zip(('coveredSeconds', 'coveredKm', 'litres'), result):
        if not isclose(report[key], value, abs_tol=1e-6):
            raise ValueError(f'{key} differs from the retained sample calculation.')
    print('Arithmetic matches. Vehicle accuracy still requires an independent reference.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('export', type=Path)
    review(json.loads(parser.parse_args().export.read_text()))
