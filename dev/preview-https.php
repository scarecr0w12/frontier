<?php

// The Codex preview terminates HTTPS and may forward its gateway hostname.
$previewHost = getenv('FRONTIER_PREVIEW_HOST');
$requestHost = $_SERVER['HTTP_HOST'] ?? '';
$previewHosts = [
    $previewHost,
    $previewHost . ':443',
    'codex-portals.api.openai.com',
    'codex-portals.api.openai.com:443',
];

if ($previewHost !== false && $previewHost !== '' && in_array($requestHost, $previewHosts, true)) {
    $_SERVER['HTTP_HOST'] = $previewHost;
    $_SERVER['HTTPS'] = 'on';
}
