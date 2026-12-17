package com.guardianlens.child_agent

import android.content.Context
import android.graphics.Bitmap
import org.tensorflow.lite.Interpreter
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt

data class NativeModerationResult(
    val probability: Float,
    val isUnsafe: Boolean,
    val elapsedMs: Long,
)

/// Runs the same exported int8 TFLite model as the Flutter moderator, but from
/// the Android service so classification can continue when Flutter is closed.
class NativeModerator(context: Context) {
    private val interpreter: Interpreter

    init {
        val modelFile = File(context.cacheDir, MODEL_FILE_NAME)
        if (!modelFile.exists() || modelFile.length() == 0L) {
            context.assets.open(MODEL_ASSET).use { input ->
                FileOutputStream(modelFile).use { output ->
                    input.copyTo(output)
                }
            }
        }
        interpreter = Interpreter(
            modelFile,
            Interpreter.Options().setNumThreads(2),
        )
    }

    fun classify(bitmap: Bitmap, threshold: Float): NativeModerationResult {
        val scaled = Bitmap.createScaledBitmap(bitmap, IMAGE_SIZE, IMAGE_SIZE, true)
        val pixels = IntArray(IMAGE_SIZE * IMAGE_SIZE)
        scaled.getPixels(pixels, 0, IMAGE_SIZE, 0, 0, IMAGE_SIZE, IMAGE_SIZE)

        val input = ByteBuffer.allocateDirect(IMAGE_SIZE * IMAGE_SIZE * 3)
            .order(ByteOrder.nativeOrder())
        for (pixel in pixels) {
            val red = (pixel shr 16) and 0xFF
            val green = (pixel shr 8) and 0xFF
            val blue = pixel and 0xFF
            input.put(quantize(red))
            input.put(quantize(green))
            input.put(quantize(blue))
        }
        input.rewind()

        val output = ByteBuffer.allocateDirect(1).order(ByteOrder.nativeOrder())
        val started = System.currentTimeMillis()
        interpreter.run(input, output)
        val elapsed = System.currentTimeMillis() - started

        val signed = output.get(0).toInt()
        val probability = (OUTPUT_SCALE * (signed - OUTPUT_ZERO_POINT))
            .coerceIn(0f, 1f)
        if (scaled !== bitmap) scaled.recycle()

        return NativeModerationResult(
            probability = probability,
            isUnsafe = probability >= threshold,
            elapsedMs = elapsed,
        )
    }

    fun close() {
        interpreter.close()
    }

    private fun quantize(channel: Int): Byte {
        val real = channel / 255f
        val value = (real / INPUT_SCALE + INPUT_ZERO_POINT)
            .roundToInt()
            .coerceIn(-128, 127)
        return (value and 0xFF).toByte()
    }

    private companion object {
        const val IMAGE_SIZE = 128
        const val MODEL_FILE_NAME = "moderator_int8.tflite"
        const val MODEL_ASSET = "models/moderator_int8.tflite"
        const val INPUT_SCALE = 1f / 255f
        const val INPUT_ZERO_POINT = -128
        const val OUTPUT_SCALE = 1f / 256f
        const val OUTPUT_ZERO_POINT = -128
    }
}
