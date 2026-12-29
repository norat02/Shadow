#ifndef MY_APPLICATION_H_
#define MY_APPLICATION_H_

#include <gtk/gtk.h>

#define MY_APPLICATION_TYPE (my_application_get_type())
#define MY_APPLICATION(obj) (G_TYPE_CHECK_INSTANCE_CAST((obj), MY_APPLICATION_TYPE, MyApplication))

G_DECLARE_FINAL_TYPE(MyApplication, my_application, MY, APPLICATION, GtkApplication)

typeof(MyApplication*) my_application_new();
