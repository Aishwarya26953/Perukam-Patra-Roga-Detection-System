import 'dart:typed_data';
import 'package:flutter/services.dart';

Future<Float32List> predict(Float32List pixels) async =>
    (await const MethodChannel('plant/offline')
        .invokeMethod<Float32List>('predict', pixels))!;
