<?php
declare(strict_types=1);

function parse_u64(string $s): ?int {
    if ($s === '' || !ctype_digit($s)) {
        return null;
    }
    return (int)$s;
}

$headerSeen = false;
$matched = 0;
$filtered = 0;
$malformed = 0;
$groups = [];

while (($raw = fgets(STDIN)) !== false) {
    $line = trim($raw);
    if ($line === '' || $line[0] === '#') {
        continue;
    }
    if (!$headerSeen && $line === 'ts,env,service,path,status,latency_ms,bytes') {
        $headerSeen = true;
        continue;
    }
    $parts = explode(',', $line);
    if (count($parts) !== 7) {
        $malformed++;
        continue;
    }
    $ts = parse_u64($parts[0]);
    [$env, $svc, $path] = [$parts[1], $parts[2], $parts[3]];
    $status = parse_u64($parts[4]);
    $lat = parse_u64($parts[5]);
    $nbytes = parse_u64($parts[6]);

    if ($ts === null || $env === '' || $svc === '' || $path === '' ||
        $status === null || $status < 100 || $status > 599 ||
        $lat === null || $nbytes === null) {
        $malformed++;
        continue;
    }
    if ($env !== 'prod' || $path === '/health') {
        $filtered++;
        continue;
    }

    $matched++;
    if (!isset($groups[$svc])) {
        $groups[$svc] = ['errors' => 0, 'bytes' => 0, 'lats' => []];
    }
    if ($status >= 500) {
        $groups[$svc]['errors']++;
    }
    $groups[$svc]['bytes'] += $nbytes;
    $groups[$svc]['lats'][] = $lat;
}

$services = [];
foreach ($groups as $name => $g) {
    $lats = $g['lats'];
    sort($lats, SORT_NUMERIC);
    $cnt = count($lats);
    $idx = intdiv(95 * $cnt + 99, 100) - 1;
    $idx = max(0, min($cnt - 1, $idx));
    $services[] = [
        'service' => $name,
        'count' => $cnt,
        'errors' => $g['errors'],
        'bytes' => $g['bytes'],
        'min_ms' => $lats[0],
        'avg_ms' => intdiv(array_sum($lats), $cnt),
        'p95_ms' => $lats[$idx],
        'max_ms' => $lats[$cnt - 1],
    ];
}

usort($services, function (array $a, array $b): int {
    if ($a['errors'] !== $b['errors']) return $b['errors'] <=> $a['errors'];
    if ($a['p95_ms'] !== $b['p95_ms']) return $b['p95_ms'] <=> $a['p95_ms'];
    return strcmp($a['service'], $b['service']);
});

echo 'RESULT=' . json_encode([
    'matched' => $matched,
    'filtered' => $filtered,
    'malformed' => $malformed,
    'services' => $services,
]) . "\n";
