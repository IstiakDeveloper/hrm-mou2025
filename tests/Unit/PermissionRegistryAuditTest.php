<?php

use App\Support\PermissionRegistry;

it('registers all permissions referenced across routes, app, and resources', function () {
    $registryKeys = PermissionRegistry::keys();
    $used = [];

    foreach (['routes', 'app', 'resources'] as $dir) {
        $basePath = base_path($dir);
        if (! is_dir($basePath)) {
            continue;
        }

        $iterator = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($basePath));
        foreach ($iterator as $file) {
            if (! $file->isFile() || ! in_array($file->getExtension(), ['php', 'tsx', 'ts'], true)) {
                continue;
            }

            $content = file_get_contents($file->getPathname());
            if ($content === false) {
                continue;
            }

            if (preg_match_all('/permission:([a-zA-Z0-9_.\-|,]+)/', $content, $matches)) {
                foreach ($matches[1] as $group) {
                    foreach (preg_split('/[|,]/', $group) ?: [] as $perm) {
                        $perm = trim($perm);
                        if ($perm !== '') {
                            $used[$perm] = true;
                        }
                    }
                }
            }

            if (preg_match_all('/hasPermission\(\s*[\'"]([a-zA-Z0-9_.\-]+)[\'"]\s*\)/', $content, $matches)) {
                foreach ($matches[1] as $perm) {
                    $used[$perm] = true;
                }
            }

            if (preg_match_all('/hasAnyPermission\(\s*\[([^\]]+)\]\s*\)/', $content, $matches)) {
                foreach ($matches[1] as $list) {
                    if (preg_match_all('/[\'"]([a-zA-Z0-9_.\-]+)[\'"]/', $list, $permMatches)) {
                        foreach ($permMatches[1] as $perm) {
                            $used[$perm] = true;
                        }
                    }
                }
            }
        }
    }

    $missing = array_values(array_diff(array_keys($used), $registryKeys));

    expect($missing)->toBe([], 'Missing permissions in config/permissions.php: '.implode(', ', $missing));
});
