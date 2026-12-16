package app.siptime.siptime_air

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import kotlin.math.cos
import kotlin.math.sin

/**
 * Render only the ticks. SystemUI can then tint them for the active theme
 * and lay out the text itself even after the app process has stopped.
 */
internal fun waterDial(percent: Int): Bitmap {
    val image = Bitmap.createBitmap(216, 216, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(image)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        strokeWidth = 8f
        strokeCap = Paint.Cap.ROUND
    }
    val lit = when (percent) {
        0 -> 0
        100 -> 36
        else -> ((36 * percent + 50) / 100).coerceIn(1, 35)
    }
    for (i in 0 until 36) {
        val radians = Math.toRadians(10.0 * i - 90)
        val x = cos(radians).toFloat()
        val y = sin(radians).toFloat()
        paint.alpha = if (i < lit) 255 else 52
        canvas.drawLine(108 + 84 * x, 108 + 84 * y, 108 + 102 * x, 108 + 102 * y, paint)
    }
    return image
}
