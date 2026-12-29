# Windows stubs

The Windows app does not take GPS attendance and has no fingerprint lock; both stay on the phone.
These packages replace `geolocator_windows` and `local_auth_windows` through `dependency_overrides`,
so the Windows build does not compile native code it never uses.
