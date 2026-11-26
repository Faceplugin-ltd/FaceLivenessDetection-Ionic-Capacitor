# Not the place for the engine

AGP refuses `implementation(files("...aar"))` on an Android **library** module, which is what a
Capacitor plugin is. The engine therefore comes in through a flat artifact module instead:

```text
example/android/libfacesdk/facerecognitionsdk.aar
```

`capacitor.settings.gradle` already includes `:libfacesdk`. For your own app, copy
`example/android/libfacesdk/` into your Android project, drop the AAR there and add
`include(":libfacesdk")` to your `settings.gradle`.
