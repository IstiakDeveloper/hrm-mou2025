<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Console\ClosureCommand;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Str;
use Inertia\Inertia;
use Inertia\Response;
use ReflectionClass;
use ReflectionFunction;
use ReflectionObject;
use Symfony\Component\Console\Command\Command;
use Symfony\Component\Console\Input\InputArgument;
use Symfony\Component\Console\Input\InputOption;

class ArtisanCommandController extends Controller
{
    /**
     * Global Symfony/Laravel console options excluded from per-command option lists.
     */
    private const GLOBAL_OPTIONS = [
        'help',
        'quiet',
        'verbose',
        'version',
        'ansi',
        'no-ansi',
        'no-interaction',
        'env',
    ];

    public function index(Request $request): Response
    {
        $scheduledExpressions = $this->scheduledCommandExpressions();
        $commands = [];

        foreach (Artisan::all() as $name => $command) {
            if ($command->isHidden() || $name === 'inspire') {
                continue;
            }

            $source = $this->resolveCommandSource($command);
            $isCustom = $source !== null && ! str_contains($source, DIRECTORY_SEPARATOR.'vendor'.DIRECTORY_SEPARATOR);

            $definition = $command->getDefinition();
            $arguments = $this->formatArguments($definition->getArguments());
            $options = $this->formatOptions($definition->getOptions());

            $category = str_contains($name, ':')
                ? explode(':', $name, 2)[0]
                : 'general';

            $commands[] = [
                'name' => $name,
                'title' => $this->buildFriendlyTitle($command, $name),
                'category' => $category,
                'description' => trim((string) $command->getDescription()) ?: 'No description provided.',
                'copy_command' => 'php artisan '.$name,
                'usage' => $this->buildUsage($name, $arguments, $options),
                'arguments' => $arguments,
                'options' => $options,
                'is_custom' => $isCustom,
                'schedule' => $scheduledExpressions[$name] ?? null,
                'source' => $this->toRelativePath($source),
            ];
        }

        usort($commands, fn (array $a, array $b) => strcmp($a['title'], $b['title']));

        $customIndex = 0;
        $systemIndex = 0;
        foreach ($commands as &$cmd) {
            if ($cmd['is_custom']) {
                $customIndex++;
                $cmd['id'] = $customIndex;
                $cmd['code'] = sprintf('CMD-%02d', $customIndex);
            } else {
                $systemIndex++;
                $cmd['id'] = $systemIndex;
                $cmd['code'] = sprintf('SYS-%03d', $systemIndex);
            }
        }
        unset($cmd);

        $customCount = count(array_filter($commands, fn (array $c) => $c['is_custom']));

        return Inertia::render('admin/artisan-commands/index', [
            'commands' => $commands,
            'stats' => [
                'custom' => $customCount,
                'total' => count($commands),
                'scheduled' => count(array_filter($commands, fn (array $c) => $c['is_custom'] && $c['schedule'] !== null)),
            ],
        ]);
    }

    /**
     * @return array<string, string>
     */
    private function scheduledCommandExpressions(): array
    {
        $map = [];

        try {
            $schedule = app(Schedule::class);
            foreach ($schedule->events() as $event) {
                $cmd = (string) ($event->command ?? '');
                if (preg_match('/artisan[\'"]?\s+([^\s]+)/', $cmd, $matches)) {
                    $map[$matches[1]] = $event->expression;
                }
            }
        } catch (\Throwable) {
            // Schedule inspection is informational only.
        }

        return $map;
    }

    private function resolveCommandSource(Command $command): ?string
    {
        try {
            if ($command instanceof ClosureCommand) {
                $ref = new ReflectionObject($command);
                if ($ref->hasProperty('callback')) {
                    $prop = $ref->getProperty('callback');
                    $prop->setAccessible(true);
                    $callback = $prop->getValue($command);
                    if ($callback instanceof \Closure) {
                        return (new ReflectionFunction($callback))->getFileName() ?: null;
                    }
                }
            }

            return (new ReflectionClass($command))->getFileName() ?: null;
        } catch (\Throwable) {
            return null;
        }
    }

    private function toRelativePath(?string $path): ?string
    {
        if ($path === null) {
            return null;
        }

        $base = rtrim(base_path(), DIRECTORY_SEPARATOR).DIRECTORY_SEPARATOR;
        $normalized = str_replace(['/', '\\'], DIRECTORY_SEPARATOR, $path);

        if (str_starts_with($normalized, $base)) {
            return str_replace('\\', '/', substr($normalized, strlen($base)));
        }

        return null;
    }

    /**
     * @param  array<string, InputArgument>  $rawArguments
     * @return array<int, array<string, mixed>>
     */
    private function formatArguments(array $rawArguments): array
    {
        $result = [];

        foreach ($rawArguments as $argument) {
            $result[] = [
                'name' => $argument->getName(),
                'required' => $argument->isRequired(),
                'default' => $this->stringifyDefault($argument->getDefault()),
                'description' => trim((string) $argument->getDescription()),
            ];
        }

        return $result;
    }

    /**
     * @param  array<string, InputOption>  $rawOptions
     * @return array<int, array<string, mixed>>
     */
    private function formatOptions(array $rawOptions): array
    {
        $result = [];

        foreach ($rawOptions as $option) {
            if (in_array($option->getName(), self::GLOBAL_OPTIONS, true)) {
                continue;
            }

            $result[] = [
                'name' => $option->getName(),
                'shortcut' => $option->getShortcut(),
                'accept_value' => $option->acceptValue(),
                'default' => $option->acceptValue() ? $this->stringifyDefault($option->getDefault()) : null,
                'description' => trim((string) $option->getDescription()),
            ];
        }

        return $result;
    }

    /**
     * @param  array<int, array<string, mixed>>  $arguments
     * @param  array<int, array<string, mixed>>  $options
     */
    private function buildUsage(string $name, array $arguments, array $options): string
    {
        $parts = ['php artisan', $name];

        foreach ($arguments as $arg) {
            $parts[] = $arg['required'] ? "<{$arg['name']}>" : "[{$arg['name']}]";
        }

        foreach ($options as $opt) {
            $parts[] = $opt['accept_value']
                ? "[--{$opt['name']}=]"
                : "[--{$opt['name']}]";
        }

        return implode(' ', $parts);
    }

    private function buildFriendlyTitle(Command $command, string $name): string
    {
        if (! ($command instanceof ClosureCommand)) {
            $shortName = (new ReflectionClass($command))->getShortName();
            $base = preg_replace('/Command$/', '', $shortName) ?: $shortName;
            $headline = Str::headline($base);

            return $this->normalizeAcronyms($headline);
        }

        $cleaned = str_replace([':', '-', '_'], ' ', $name);

        return $this->normalizeAcronyms(Str::headline($cleaned));
    }

    private function normalizeAcronyms(string $title): string
    {
        $replacements = [
            '/\bHr\b/' => 'HR',
            '/\bPf\b/' => 'PF',
            '/\bMc\b/' => 'MC',
            '/\bMis\b/' => 'MIS',
            '/\bId\b/' => 'ID',
            '/\bXlsx\b/' => '(XLSX)',
            '/\bXls\b/' => '(XLS)',
            '/\bCsv\b/' => '(CSV)',
            '/\bJson\b/' => '(JSON)',
        ];

        $normalized = preg_replace(array_keys($replacements), array_values($replacements), $title) ?? $title;

        return trim(preg_replace('/\s+/', ' ', $normalized) ?? $normalized);
    }

    private function stringifyDefault(mixed $default): ?string
    {
        if ($default === null || $default === false || $default === []) {
            return null;
        }

        if (is_array($default)) {
            return implode(', ', $default);
        }

        return (string) $default;
    }
}
