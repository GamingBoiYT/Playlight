package com.limelight.lindo;

import android.graphics.Canvas;
import android.graphics.ColorFilter;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.PixelFormat;
import android.graphics.Rect;
import android.graphics.drawable.Drawable;

/**
 * A rounded rectangle with continuous (Apple-style) corners, an optional soft drop shadow,
 * and an optional focus ring drawn just outside the bounds (parents must not clip children).
 */
public class Squircle extends Drawable {
    private final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint shadow = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint stroke = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path path = new Path();
    private final Path other = new Path();
    private final float radius;
    private final int color;
    private int focusColor;
    private int edgeColor;
    private float edgeWidth;
    private int ringColor;
    private float ringWidth;
    private float ringGap;
    private float shadowUnit;
    private int shadowNear;
    private int shadowFar;
    private boolean focused;

    public Squircle(int color, float radius) {
        this.color = color;
        this.focusColor = color;
        this.radius = radius;
        stroke.setStyle(Paint.Style.STROKE);
    }

    public Squircle edge(int color, float width) {
        edgeColor = color;
        edgeWidth = width;
        return this;
    }

    public Squircle ring(int color, float width, float gap) {
        ringColor = color;
        ringWidth = width;
        ringGap = gap;
        return this;
    }

    public Squircle focusFill(int color) {
        focusColor = color;
        return this;
    }

    /** @param unit size of one design pixel; near/far are the colours of the two shadow layers */
    public Squircle shadow(float unit, int near, int far) {
        shadowUnit = unit;
        shadowNear = near;
        shadowFar = far;
        return this;
    }

    /** Continuous-curvature corner, built from the control points Apple's rounded rects use. */
    static void build(Path p, float l, float t, float r, float b, float rad) {
        p.reset();
        float max = Math.min(r - l, b - t) / 2f / 1.528665f;
        float k = Math.max(0f, Math.min(rad, max));
        p.moveTo(l + 1.528665f * k, t);
        p.lineTo(r - 1.528665f * k, t);
        p.cubicTo(r - 1.088493f * k, t, r - 0.868407f * k, t, r - 0.669934f * k, t + 0.065496f * k);
        p.lineTo(r - 0.631494f * k, t + 0.074911f * k);
        p.cubicTo(r - 0.372824f * k, t + 0.169059f * k, r - 0.169059f * k, t + 0.372824f * k, r - 0.074911f * k, t + 0.631494f * k);
        p.cubicTo(r, t + 0.868407f * k, r, t + 1.088493f * k, r, t + 1.528665f * k);
        p.lineTo(r, b - 1.528665f * k);
        p.cubicTo(r, b - 1.088493f * k, r, b - 0.868407f * k, r - 0.065496f * k, b - 0.669934f * k);
        p.lineTo(r - 0.074911f * k, b - 0.631494f * k);
        p.cubicTo(r - 0.169059f * k, b - 0.372824f * k, r - 0.372824f * k, b - 0.169059f * k, r - 0.631494f * k, b - 0.074911f * k);
        p.cubicTo(r - 0.868407f * k, b, r - 1.088493f * k, b, r - 1.528665f * k, b);
        p.lineTo(l + 1.528665f * k, b);
        p.cubicTo(l + 1.088493f * k, b, l + 0.868407f * k, b, l + 0.669934f * k, b - 0.065496f * k);
        p.lineTo(l + 0.631494f * k, b - 0.074911f * k);
        p.cubicTo(l + 0.372824f * k, b - 0.169059f * k, l + 0.169059f * k, b - 0.372824f * k, l + 0.074911f * k, b - 0.631494f * k);
        p.cubicTo(l, b - 0.868407f * k, l, b - 1.088493f * k, l, b - 1.528665f * k);
        p.lineTo(l, t + 1.528665f * k);
        p.cubicTo(l, t + 1.088493f * k, l, t + 0.868407f * k, l + 0.065496f * k, t + 0.669934f * k);
        p.lineTo(l + 0.074911f * k, t + 0.631494f * k);
        p.cubicTo(l + 0.169059f * k, t + 0.372824f * k, l + 0.372824f * k, t + 0.169059f * k, l + 0.631494f * k, t + 0.074911f * k);
        p.cubicTo(l + 0.868407f * k, t, l + 1.088493f * k, t, l + 1.528665f * k, t);
        p.close();
    }

    @Override
    protected void onBoundsChange(Rect b) {
        build(path, b.left, b.top, b.right, b.bottom, radius);
    }

    @Override
    public void draw(Canvas canvas) {
        int c = focused ? focusColor : color;
        fill.setColor(c);
        if (shadowUnit > 0) {
            shadow.setColor(c);
            shadow.setShadowLayer(14 * shadowUnit, 0, 10 * shadowUnit, shadowFar);
            canvas.drawPath(path, shadow);
            shadow.setShadowLayer(2 * shadowUnit, 0, 2 * shadowUnit, shadowNear);
            canvas.drawPath(path, shadow);
        }
        canvas.drawPath(path, fill);
        Rect b = getBounds();
        if (edgeWidth > 0 && !(focused && focusColor != color)) {
            float h = edgeWidth / 2f;
            build(other, b.left + h, b.top + h, b.right - h, b.bottom - h, radius - h);
            stroke.setColor(edgeColor);
            stroke.setStrokeWidth(edgeWidth);
            canvas.drawPath(other, stroke);
        }
        if (focused && ringWidth > 0) {
            float o = ringGap + ringWidth / 2f;
            build(other, b.left - o, b.top - o, b.right + o, b.bottom + o, radius + o);
            stroke.setColor(ringColor);
            stroke.setStrokeWidth(ringWidth);
            canvas.drawPath(other, stroke);
        }
    }

    @Override
    public boolean isStateful() {
        return ringWidth > 0 || focusColor != color;
    }

    @Override
    protected boolean onStateChange(int[] states) {
        boolean now = false;
        for (int s : states) {
            if (s == android.R.attr.state_focused) {
                now = true;
                break;
            }
        }
        if (now != focused) {
            focused = now;
            invalidateSelf();
            return true;
        }
        return false;
    }

    @Override
    public void setAlpha(int alpha) {
        fill.setAlpha(alpha);
    }

    @Override
    public void setColorFilter(ColorFilter colorFilter) {
        fill.setColorFilter(colorFilter);
    }

    @Override
    public int getOpacity() {
        return PixelFormat.TRANSLUCENT;
    }
}
