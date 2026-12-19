/* Presentation only. GtkEntry keeps all editing, activation and focus handling.
 * The only input read by this module is the character count. */
#include <gtk/gtk.h>
#include <math.h>

G_MODULE_EXPORT const guint module_major_version = 5;
G_MODULE_EXPORT const guint module_minor_version = 0;

enum { MAX_DOTS = 12, SPACING = 17 };

typedef struct {
    gint64 start;
    double from, to;
} Motion;

typedef struct {
    Motion positions[MAX_DOTS], dots[MAX_DOTS];
    gint64 opened, changed, rejected;
    guint length, tick;
} Field;

/* Critically damped response, k = 1400. Sample the old trajectory before
 * retargeting it so that even a rapid backspace doesn't snap the line. */
static double progress(gint64 now, gint64 start) {
    double t = MAX(0, now - start) * sqrt(1400.) / G_USEC_PER_SEC;
    return t >= 11 ? 1 : 1 - (1 + t) * exp(-t);
}

static double sample(Motion m, gint64 now) {
    return m.from + (m.to - m.from) * progress(now, m.start);
}

static void aim(Motion *m, double target, gint64 now) {
    if (m->to != target)
        *m = (Motion){ now, sample(*m, now), target };
}

static gboolean tick(GtkWidget *widget, GdkFrameClock *clock, gpointer data) {
    Field *field = data;
    gtk_widget_queue_draw(widget);
    if (gdk_frame_clock_get_frame_time(clock) - MAX(field->changed, field->rejected) < 330000)
        return G_SOURCE_CONTINUE;
    field->tick = 0;
    return G_SOURCE_REMOVE;
}

static void animate(GtkWidget *widget, Field *field) {
    if (!field->tick)
        field->tick = gtk_widget_add_tick_callback(widget, tick, field, NULL);
}

static void changed(GtkEntry *entry, Field *field) {
    guint n = gtk_entry_get_text_length(entry);
    if (n == field->length) return;
    gint64 now = g_get_monotonic_time();
    int count = MIN(n, MAX_DOTS);
    if (!field->length && now - field->changed > 330000) field->opened = now;
    for (int i = 0; i < MAX_DOTS; i++) {
        /* Disappearing dots stay on their own tracks, including on Ctrl+U. */
        if (i < count) {
            double x = SPACING * (i - .5 * (count - 1));
            if (sample(field->dots[i], now) < .001)
                field->positions[i] = (Motion){ now, x + (i ? 4 : 0), x };
            else
                aim(&field->positions[i], x, now);
        }
        aim(&field->dots[i], i < count, now);
    }
    /* No scrolling or layout changes for long passphrases. */
    if (n > MAX_DOTS && n > field->length)
        field->dots[MAX_DOTS - 1] = (Motion){ now, .36, 1 };
    field->length = n;
    field->changed = now;
    animate(GTK_WIDGET(entry), field);
}

static void sensitive(GtkWidget *entry, GParamSpec *spec, Field *field) {
    (void)spec;
    /* gtklock re-enables editing when a check has failed. */
    if (gtk_widget_get_sensitive(entry)) {
        field->rejected = g_get_monotonic_time();
        animate(entry, field);
    }
}

static void color(cairo_t *cr, GdkRGBA c, double alpha) {
    cairo_set_source_rgba(cr, c.red, c.green, c.blue, c.alpha * alpha);
}

static gboolean paint(GtkWidget *entry, cairo_t *cr, Field *field) {
    GtkStyleContext *style = gtk_widget_get_style_context(entry);
    GdkRGBA base, accent, ink, error;
    if (!gtk_style_context_lookup_color(style, "rice_lock_base", &base) ||
        !gtk_style_context_lookup_color(style, "rice_lock_accent", &accent) ||
        !gtk_style_context_lookup_color(style, "rice_lock_ink", &ink) ||
        !gtk_style_context_lookup_color(style, "rice_lock_error", &error))
        return FALSE;  /* Native masked entry if the theme isn't loaded. */

    gint64 now = g_get_monotonic_time();
    double width = gtk_widget_get_allocated_width(entry);
    double cy = gtk_widget_get_allocated_height(entry) * .5;
    double failure = MIN(1., (now - field->rejected) / 300000.);
    double shake = 5 * sin(failure * 4 * G_PI) * pow(1 - failure, 2);
    double cx = width * .5 + shake;
    double pulse = 1 - progress(now, field->changed);
    double radius = cy - 1.5;
    double span = width * .5 - radius - 5 - 24 * (1 - progress(now, field->opened));

    cairo_new_path(cr);
    cairo_arc(cr, cx + span, cy, radius, -G_PI_2, G_PI_2);
    cairo_arc(cr, cx - span, cy, radius, G_PI_2, 3 * G_PI_2);
    cairo_close_path(cr);
    color(cr, base, .54);
    cairo_fill_preserve(cr);
    cairo_set_line_width(cr, 1.6);
    color(cr, accent, gtk_widget_get_sensitive(entry) ? .65 + .3 * pulse : .95);
    cairo_stroke_preserve(cr);
    color(cr, error, 1 - failure);
    cairo_stroke(cr);

    for (int i = 0; i < MAX_DOTS; i++) {
        double p = sample(field->dots[i], now);
        if (p < .001) continue;
        double r = 5.2 * (1 - pow(1 - p, 3) + .1 * sin(G_PI * p));
        double y = cy + 8 * (1 - p) - 2 * sin(G_PI * p);
        cairo_arc(cr, cx + sample(field->positions[i], now), y, r, 0, 2 * G_PI);
        color(cr, ink, p * (i == 0 && field->length > MAX_DOTS ? .48 : 1));
        cairo_fill(cr);
    }
    return TRUE;
}

/* The compositor has already secured the screen. Only draw over gtklock's
 * opaque wallpaper. Never delay the lock or animate the Wayland surface. */
typedef struct {
    gint64 start;
    double shade;
} Intro;

static gboolean shade(GtkWidget *overlay, cairo_t *cr, GtkWidget *clock) {
    (void)overlay;
    Intro *intro = g_object_get_data(G_OBJECT(clock), "nicerice-intro");
    if (intro->shade > 0) {
        cairo_set_source_rgba(cr, 0, 0, 0, intro->shade);
        cairo_paint(cr);
    }
    return FALSE;
}

static gboolean arrive(GtkWidget *clock, GdkFrameClock *frames, gpointer data) {
    Intro *intro = data;
    gint64 now = gdk_frame_clock_get_frame_time(frames);
    if (!intro->start) intro->start = now;
    double t = CLAMP((now - intro->start) / 540000., 0., 1.);
    double remaining = pow(1 - t, 3) * (1 + 3 * t);
    intro->shade = .68 * pow(1 - t, 3);
    gtk_widget_set_opacity(clock, 1 - remaining);
    gtk_widget_set_margin_top(clock, round(48 * remaining));
    GtkWidget *overlay = gtk_widget_get_ancestor(clock, GTK_TYPE_OVERLAY);
    if (overlay) gtk_widget_queue_draw(overlay);
    return t < 1;
}

static void attach(GtkWidget *widget, gpointer unused) {
    (void)unused;
    if (GTK_IS_CONTAINER(widget))
        gtk_container_forall(GTK_CONTAINER(widget), attach, NULL);
    gboolean clock = GTK_IS_BOX(widget) && !g_strcmp0(gtk_widget_get_name(widget), "time-box");
    if (!clock && !GTK_IS_ENTRY(widget)) return;
    gboolean motion = TRUE;
    g_object_get(gtk_widget_get_settings(widget), "gtk-enable-animations", &motion, NULL);
    if (!motion) return;
    if (clock) {
        GtkWidget *overlay = gtk_widget_get_ancestor(widget, GTK_TYPE_OVERLAY);
        if (!overlay || g_object_get_data(G_OBJECT(widget), "nicerice-intro")) return;
        Intro *intro = g_new0(Intro, 1);
        intro->shade = .68;
        g_object_set_data_full(G_OBJECT(widget), "nicerice-intro", intro, g_free);
        g_signal_connect_object(overlay, "draw", G_CALLBACK(shade), widget, G_CONNECT_AFTER);
        gtk_widget_set_opacity(widget, 0);
        gtk_widget_set_margin_top(widget, 48);
        gtk_widget_add_tick_callback(widget, arrive, intro, NULL);
        return;
    }
    if (gtk_entry_get_visibility(GTK_ENTRY(widget)) ||
        g_strcmp0(gtk_widget_get_name(widget), "input-field") ||
        g_object_get_data(G_OBJECT(widget), "nicerice-dots")) return;
    Field *field = g_new0(Field, 1);
    g_object_set_data_full(G_OBJECT(widget), "nicerice-dots", field, g_free);
    g_signal_connect(widget, "draw", G_CALLBACK(paint), field);
    g_signal_connect(widget, "changed", G_CALLBACK(changed), field);
    g_signal_connect(widget, "notify::sensitive", G_CALLBACK(sensitive), field);
    changed(GTK_ENTRY(widget), field);
}

/* Only use public GTK APIs. No dependency on gtklock's private struct layout. */
struct GtkLock;
struct Window;
G_MODULE_EXPORT void on_window_create(struct GtkLock *app, struct Window *win) {
    (void)app;
    (void)win;
    GList *windows = gtk_window_list_toplevels();
    for (GList *w = windows; w; w = w->next)
        attach(GTK_WIDGET(w->data), NULL);
    g_list_free(windows);
}
