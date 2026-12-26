package com.example.plant_detect_pro

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.nio.FloatBuffer
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val env by lazy { OrtEnvironment.getEnvironment() }
    private var model: OrtSession? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "plant/offline")
            .setMethodCallHandler { call, reply ->
                if (call.method != "predict") {
                    reply.notImplemented()
                    return@setMethodCallHandler
                }
                val pixels = call.arguments as FloatArray
                worker.execute {
                    try {
                        val session = model ?: assets.open("flutter_assets/assets/model.onnx").use {
                            env.createSession(it.readBytes()).also { loaded -> model = loaded }
                        }
                        val scores = OnnxTensor.createTensor(env, FloatBuffer.wrap(pixels),
                            longArrayOf(1, 3, 224, 224)).use { tensor ->
                            session.run(mapOf("pixel_values" to tensor)).use { output ->
                                ((output[0].value as Array<*>)[0] as FloatArray).copyOf()
                            }
                        }
                        runOnUiThread { reply.success(scores) }
                    } catch (e: Exception) {
                        runOnUiThread { reply.error("offline", e.message, null) }
                    }
                }
            }
    }

    override fun onDestroy() {
        worker.execute { model?.close() }
        worker.shutdown()
        super.onDestroy()
    }
}
