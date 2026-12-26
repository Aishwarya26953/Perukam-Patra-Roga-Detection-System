import 'dart:js_interop';
import 'dart:typed_data';

@JS('predictPlant')
external JSPromise<JSFloat32Array> _predict(JSFloat32Array pixels);

Future<Float32List> predict(Float32List pixels) async =>
    (await _predict(pixels.toJS).toDart).toDart;
