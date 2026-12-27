// tahoe-despertar <segundos>: espera hasta esa hora y termina. Si el portátil está suspendido, el reloj lo despierta.
// Es lo único que hace: por eso el permiso (cap_wake_alarm) lo lleva este programa y no la sesión entera.
#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/prctl.h>
#include <sys/timerfd.h>
#include <unistd.h>
int main(int c, char **v)
{
    char *fin;
    if (c != 2) return 2;
    errno = 0;
    const long long t = strtoll(v[1], &fin, 10);
    if (errno || *fin || t <= 0) return 2;
    const pid_t padre = getppid();
    prctl(PR_SET_PDEATHSIG, SIGTERM); // si el escritorio se cierra, esto también
    if (getppid() != padre) return 1;
    const int f = timerfd_create(CLOCK_REALTIME_ALARM, TFD_CLOEXEC);
    const struct itimerspec s = {.it_value = {.tv_sec = t}};
    uint64_t n;
    if (f < 0 || timerfd_settime(f, TFD_TIMER_ABSTIME, &s, 0)) return 1;
    return read(f, &n, sizeof n) != sizeof n;
}
