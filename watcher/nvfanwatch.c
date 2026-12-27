// SPDX-License-Identifier: GPL-2.0-only
// Policy and ACPI reader from edp1096/dgx-spark-fan-override.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <syslog.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define FAN "/sys/devices/faux/gx10_breeze/policy_deci_c"
/* Custom temperature thresholds, not EC firmware profiles. */
static const int on_temp[] = {0, 85000, 80000, 75000};
static volatile sig_atomic_t stopping;
static void interrupted(int sig) { (void)sig; stopping = 1; }

static int read_text(const char *path, char *out, size_t size)
{
    FILE *f = fopen(path, "r");
    if (!f) return -1;
    bool ok = fgets(out, (int)size, f) != NULL;
    fclose(f);
    if (!ok) return -1;
    out[strcspn(out, "\r\n")] = 0;
    return 0;
}

static int hottest(void)
{
    glob_t g = {0};
    int maximum = -1;
    if (glob("/sys/class/thermal/thermal_zone*/type", 0, NULL, &g)) {
        globfree(&g);
        return -1;
    }
    for (size_t i = 0; i < g.gl_pathc; ++i) {
        char type[128], value[128], path[512], *end;
        if (read_text(g.gl_pathv[i], type, sizeof(type))) goto fail;
        if (strcmp(type, "acpitz")) continue;
        if (snprintf(path, sizeof(path), "%s", g.gl_pathv[i]) >= (int)sizeof(path)) goto fail;
        strcpy(strrchr(path, '/') + 1, "temp");
        if (read_text(path, value, sizeof(value))) goto fail;
        errno = 0;
        long temp = strtol(value, &end, 10);
        if (errno || end == value || *end || temp < 0 || temp > 150000) goto fail;
        if (temp > maximum) maximum = (int)temp;
    }
    globfree(&g);
    return maximum;
fail:
    globfree(&g);
    return -1;
}

static bool choose_max(int temperature, bool current, int profile)
{
    return current ? temperature >= on_temp[profile] - 5000
                   : temperature >= on_temp[profile];
}

static int request(bool maximum)
{
    const char *text = maximum ? "1010" : "0";
    int fd = open(FAN, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return -1;
    ssize_t n = write(fd, text, strlen(text));
    int error = errno;
    if (close(fd)) return -1;
    if (n == (ssize_t)strlen(text)) return 0;
    errno = n < 0 ? error : EIO;
    return -1;
}

int main(int argc, char **argv)
{
    if (argc == 2 && !strcmp(argv[1], "--help")) {
        puts("gx10-breeze watch [1|2|3] or gx10-breeze max (foreground)");
        return 0;
    }
    bool manual = argc == 2 && !strcmp(argv[1], "--max");
    if (!manual && (argc != 3 || strcmp(argv[1], "--profile") ||
        strlen(argv[2]) != 1 || !strchr("123", argv[2][0]))) return 2;
    int profile = manual ? 2 : argv[2][0] - '0';
    struct sigaction sa = {.sa_handler = interrupted};
    sigemptyset(&sa.sa_mask);
    if (sigaction(SIGINT, &sa, NULL) || sigaction(SIGTERM, &sa, NULL)) return 1;
    bool maximum = false;
    int failed = 0, waits = 0;
    while (!stopping) {
        int temp = hottest();
        if (temp <= 0) {
            fprintf(stderr, "Invalid ACPI temperature, releasing control\n");
            failed = 1;
            break;
        }
        bool want = manual || choose_max(temp, maximum, profile);
        if ((want || maximum) && request(want)) {
            if (want && !maximum && (errno == EAGAIN || errno == EBUSY) && ++waits < 41) {
                usleep(250000);
                continue;
            }
            perror("GX10 fan policy");
            failed = 1;
            break;
        }
        waits = 0;
        if (want != maximum)
            fprintf(stderr, "%.1f C -> %s\n", temp / 1000., want ? "MAX" : "AUTO");
        maximum = want;
        sleep(2);
    }
    if ((failed || maximum) && request(false)) {
        perror("AUTO release");
        return 1;
    }
    return failed;
}
