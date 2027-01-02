#ifndef STREAMLY_RTC_PLATFORM_H
#define STREAMLY_RTC_PLATFORM_H

// Keep Winsock ahead of windows.h in both native translation units.
#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>

typedef SRWLOCK BrtcMutex;
#define BRTC_MUTEX_INIT SRWLOCK_INIT
static inline void brtc_lock(BrtcMutex *m) { AcquireSRWLockExclusive(m); }
static inline void brtc_unlock(BrtcMutex *m) { ReleaseSRWLockExclusive(m); }
#else
#include <arpa/inet.h>
#include <pthread.h>

typedef pthread_mutex_t BrtcMutex;
#define BRTC_MUTEX_INIT PTHREAD_MUTEX_INITIALIZER
static inline void brtc_lock(BrtcMutex *m) { pthread_mutex_lock(m); }
static inline void brtc_unlock(BrtcMutex *m) { pthread_mutex_unlock(m); }
#endif

#endif
