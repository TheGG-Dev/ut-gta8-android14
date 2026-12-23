/*
 * gta8-nodots: LD_PRELOAD shim for lomiri-system-compositor-spinner that hides
 * the animated loading dots and keeps the background + logo.
 *
 * Per frame the spinner calls glDrawArrays() for: 1) wallpaper backdrop,
 * 2) logo, 3-7) the five dots (see spinner/eglspinner.cpp). Let the first two
 * through and drop the rest; the counter resets on eglSwapBuffers().
 *
 * build: gcc -O2 -shared -fPIC -o gta8-nodots.so gta8-nodots.c -ldl
 */
#define _GNU_SOURCE
#include <dlfcn.h>

typedef unsigned int GLenum;
typedef int GLint;
typedef int GLsizei;
typedef unsigned int EGLBoolean;

static int draws;

void glDrawArrays(GLenum mode, GLint first, GLsizei count)
{
    static void (*real)(GLenum, GLint, GLsizei);
    if (!real)
        real = (void (*)(GLenum, GLint, GLsizei))dlsym(RTLD_NEXT, "glDrawArrays");
    if (draws++ < 2 && real)
        real(mode, first, count);
}

EGLBoolean eglSwapBuffers(void *dpy, void *surface)
{
    static EGLBoolean (*real)(void *, void *);
    if (!real)
        real = (EGLBoolean (*)(void *, void *))dlsym(RTLD_NEXT, "eglSwapBuffers");
    draws = 0;
    return real ? real(dpy, surface) : 0;
}
