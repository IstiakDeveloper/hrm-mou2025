<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('code') - @yield('title')</title>
    <style>
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
            background: #f4f4f5;
            color: #18181b;
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 16px;
        }
        .card {
            background: #ffffff;
            border: 1px solid #e4e4e7;
            border-radius: 16px;
            max-width: 520px;
            width: 100%;
            padding: 28px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.06);
        }
        .badge {
            display: inline-block;
            background: #fef2f2;
            color: #b91c1c;
            border: 1px solid #fecaca;
            border-radius: 9999px;
            font-size: 12px;
            font-weight: 800;
            padding: 3px 10px;
            margin-bottom: 10px;
        }
        h1 { font-size: 20px; font-weight: 700; margin-bottom: 4px; }
        .sub { font-size: 13px; color: #71717a; margin-bottom: 16px; }
        .reason-box {
            background: #fafafa;
            border: 1px solid #e4e4e7;
            border-radius: 12px;
            padding: 14px;
            margin-bottom: 18px;
        }
        .reason-label {
            font-size: 11px;
            font-weight: 700;
            text-transform: uppercase;
            color: #71717a;
            margin-bottom: 6px;
        }
        .reason-text { font-size: 13px; font-weight: 600; color: #27272a; line-height: 1.5; }
        .actions { display: flex; gap: 10px; flex-wrap: wrap; justify-content: flex-end; }
        .btn {
            display: inline-flex;
            align-items: center;
            padding: 8px 14px;
            border-radius: 8px;
            font-size: 12px;
            font-weight: 600;
            text-decoration: none;
            cursor: pointer;
            border: 1px solid #d4d4d8;
            background: #fff;
            color: #27272a;
        }
        .btn-primary { background: #059669; border-color: #059669; color: #fff; }
    </style>
</head>
<body>
    <div class="card">
        <span class="badge">HTTP @yield('code')</span>
        <h1>@yield('title')</h1>
        <p class="sub">@yield('subtitle')</p>
        <div class="reason-box">
            <div class="reason-label">কেন এই সমস্যা হয়েছে (Reason)</div>
            <div class="reason-text">@yield('message')</div>
        </div>
        <div class="actions">
            <button type="button" class="btn" onclick="window.history.back()">Go Back</button>
            <button type="button" class="btn" onclick="window.location.reload()">Reload</button>
            <a href="{{ url('/dashboard') }}" class="btn btn-primary">Dashboard</a>
        </div>
    </div>
</body>
</html>
