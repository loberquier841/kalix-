#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif
#include <gio/gio.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  gboolean dragging;
  int drag_start_x;
  int drag_start_y;
  int window_start_x;
  int window_start_y;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void begin_drag(GtkGestureDrag* gesture, gdouble offset_x, gdouble offset_y, MyApplication* self) {
  if (self->dragging) return;
  GtkWindow* window = GTK_WINDOW(gtk_widget_get_toplevel(GTK_WIDGET(gesture)));
  if (!GTK_IS_WINDOW(window)) return;
  self->dragging = TRUE;
  self->drag_start_x = (int)offset_x;
  self->drag_start_y = (int)offset_y;
  gtk_window_get_position(window, &self->window_start_x, &self->window_start_y);
}

static void update_drag(GtkGestureDrag* gesture, gdouble offset_x, gdouble offset_y, MyApplication* self) {
  if (!self->dragging) return;
  GtkWindow* window = GTK_WINDOW(gtk_widget_get_toplevel(GTK_WIDGET(gesture)));
  if (!GTK_IS_WINDOW(window)) return;
  int new_x = self->window_start_x + (int)(offset_x - self->drag_start_x);
  int new_y = self->window_start_y + (int)(offset_y - self->drag_start_y);
  gtk_window_move(window, new_x, new_y);
}

static void end_drag(GtkGestureDrag* gesture, gdouble offset_x, gdouble offset_y, MyApplication* self) {
  self->dragging = FALSE;
}

static gboolean on_key_press(GtkEventControllerKey* controller, guint keyval, guint keycode, GdkModifierType state, MyApplication* self) {
  if (keyval == GDK_KEY_F11) {
    GList* windows = gtk_application_get_windows(GTK_APPLICATION(self));
    if (windows != nullptr) {
      GtkWindow* window = GTK_WINDOW(windows->data);
      if (gtk_window_is_fullscreen(window)) {
        gtk_window_unfullscreen(window);
      } else {
        gtk_window_fullscreen(window);
      }
    }
    return TRUE;
  }
  return FALSE;
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Save window geometry to GSettings.
static void save_window_geometry(GtkWindow* window) {
  g_autoptr(GSettings) settings = g_settings_new("fr.kalix.kalix");
  int x, y, width, height;
  gtk_window_get_position(window, &x, &y);
  gtk_window_get_size(window, &width, &height);
  g_settings_set(settings, "window-x", "i", x);
  g_settings_set(settings, "window-y", "i", y);
  g_settings_set(settings, "window-width", "i", width);
  g_settings_set(settings, "window-height", "i", height);
  g_settings_set_boolean(settings, "window-maximized", gtk_window_is_maximized(window));
  g_settings_set_boolean(settings, "window-fullscreen", gtk_window_is_fullscreen(window));
}

// Load window geometry from GSettings.
static void load_window_geometry(GtkWindow* window) {
  g_autoptr(GSettings) settings = g_settings_new("fr.kalix.kalix");
  gboolean maximized = g_settings_get_boolean(settings, "window-maximized");
  if (maximized) {
    gtk_window_maximize(window);
    return;
  }
  gboolean fullscreen = g_settings_get_boolean(settings, "window-fullscreen");
  if (fullscreen) {
    gtk_window_fullscreen(window);
    return;
  }
  int x = g_settings_get_int(settings, "window-x");
  int y = g_settings_get_int(settings, "window-y");
  int width = g_settings_get_int(settings, "window-width");
  int height = g_settings_get_int(settings, "window-height");
  if (width > 0 && height > 0) {
    gtk_window_move(window, x, y);
    gtk_window_resize(window, width, height);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // Premium macOS-like window configuration
  // Transparent titlebar with hidden title, full-size content view
  gtk_window_set_titlebar(window, nullptr);
  gtk_window_set_decorated(window, TRUE);
  gtk_window_set_hide_titlebar_when_maximized(window, TRUE);
  gtk_window_set_title(window, "");

  // Enable window dragging on the background (like macOS isMovableByWindowBackground)
  GtkGesture* drag_gesture = gtk_gesture_drag_new();
  gtk_gesture_set_button(GTK_GESTURE(drag_gesture), 0);  // All buttons
  gtk_event_controller_set_propagation_phase(GTK_EVENT_CONTROLLER(drag_gesture), GTK_PHASE_CAPTURE);
  g_signal_connect(drag_gesture, "drag-begin", G_CALLBACK(begin_drag), self);
  g_signal_connect(drag_gesture, "drag-update", G_CALLBACK(update_drag), self);
  g_signal_connect(drag_gesture, "drag-end", G_CALLBACK(end_drag), self);
  gtk_widget_add_controller(GTK_WIDGET(window), GTK_EVENT_CONTROLLER(drag_gesture));

  // Fullscreen toggle on F11
  GtkEventControllerKey* key_controller = gtk_event_controller_key_new();
  g_signal_connect(key_controller, "key-pressed", G_CALLBACK(on_key_press), self);
  gtk_widget_add_controller(GTK_WIDGET(window), GTK_EVENT_CONTROLLER(key_controller));

  // Set default and minimum sizes matching macOS
  gtk_window_set_default_size(window, 1440, 900);
  gtk_window_set_resizable(window, TRUE);
  GdkGeometry geometry = {0};
  geometry.min_width = 1000;
  geometry.min_height = 650;
  gtk_window_set_geometry_hints(window, nullptr, &geometry, GDK_HINT_MIN_SIZE);

  // Set window icon from installed theme
  GdkPixbuf* kalix_icon = gdk_pixbuf_new_from_file_at_size(
      "/usr/share/icons/hicolor/512x512/apps/fr.kalix.kalix.png", 64, 64, nullptr);
  if (kalix_icon == nullptr) {
    // Fallback for development builds
    kalix_icon = gdk_pixbuf_new_from_file(
        "linux/runner/icons/tena_icon.png", nullptr);
  }
  if (kalix_icon != nullptr) {
    gtk_window_set_icon(window, kalix_icon);
    g_object_unref(kalix_icon);
  }

  // Restore window geometry
  load_window_geometry(window);

  // Save geometry on changes
  g_signal_connect(window, "configure-event", G_CALLBACK(+[](GtkWidget* w, GdkEvent* e, gpointer) -> gboolean {
    if (e->type == GDK_CONFIGURE) {
      save_window_geometry(GTK_WINDOW(w));
    }
    return FALSE;
  }), nullptr);
  g_signal_connect(window, "window-state-event", G_CALLBACK(+[](GtkWidget* w, GdkEvent* e, gpointer) -> gboolean {
    save_window_geometry(GTK_WINDOW(w));
    return FALSE;
  }), nullptr);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                      "application-id", APPLICATION_ID, "flags",
                                      G_APPLICATION_NON_UNIQUE, nullptr));
}