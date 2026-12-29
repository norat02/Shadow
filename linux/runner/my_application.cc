#include "my_application.h"

#include <flutter_linux.h>

#include <cstring>

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  g_autoptr(FlutterEngine) flutter_engine =
      flutter_engine_new_from_project(
          flutter_project_new(g_application_get_application_id(application),
                             self->dart_entrypoint_arguments));

  GtkWidget* flutter_view = fl_view_new(flutter_engine);
  gtk_widget_show(flutter_view);

  GtkWidget* window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  gtk_window_set_title(GTK_WINDOW(window), "shadowchat_zero_max");
  gtk_window_set_default_size(GTK_WINDOW(window), 1280, 720);
  gtk_container_add(GTK_CONTAINER(window), flutter_view);
  gtk_widget_show(window);

  fl_engine_run(flutter_engine);
}

static void my_application_open(GApplication* application,
                                GFile** files,
                                gint n_files,
                                const char* hint) {
  // TODO: handle open events.
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->open = my_application_open;
}

static void my_application_init(MyApplication* self) {
  self->dart_entrypoint_arguments = nullptr;
}

static void my_application_dispose(GApplication* object) {
  MyApplication* self = MY_APPLICATION(object);
  if (self->dart_entrypoint_arguments) {
    g_strfreev(self->dart_entrypoint_arguments);
  }
  G_DEFINE_TYPE_EXTENDED(MyApplication, my_application, GTK_TYPE_APPLICATION,
                         0, G_IMPLEMENT_INTERFACE(G_TYPE_APPLICATION,
                                                 g_application_default_iface))
}

static void my_application_finalize(GApplication* object) {
  MyApplication* self = MY_APPLICATION(object);
  if (self->dart_entrypoint_arguments) {
    g_strfreev(self->dart_entrypoint_arguments);
  }
}

static void my_application_new() {
  // TODO: Add your own command line arguments parsing.
  return g_object_new(MY_APPLICATION_TYPE,
                      "application-id", APPLICATION_ID,
                      "flags", G_APPLICATION_NON_UNIQUE,
                      NULL);
}

static void my_application_dispose(GApplication* object) {
  MyApplication* self = MY_APPLICATION(object);
  if (self->dart_entrypoint_arguments) {
    g_strfreev(self->dart_entrypoint_arguments);
  }
}

static void my_application_finalize(GApplication* object) {
  MyApplication* self = MY_APPLICATION(object);
  if (self->dart_entrypoint_arguments) {
    g_strfreev(self->dart_entrypoint_arguments);
  }
}

static MyApplication* my_application_new() {
  // TODO: Add your own command line arguments parsing.
  return g_object_new(MY_APPLICATION_TYPE,
                      "application-id", APPLICATION_ID,
                      "flags", G_APPLICATION_NON_UNIQUE,
                      NULL);
}
