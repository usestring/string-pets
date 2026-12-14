#import "resource_monitor.h"
#include <mach/mach.h>
#include <sys/resource.h>
#include <time.h>

void rm_snapshot(RMSnapshot *out) {
    out->wall_ns = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    struct rusage ru;
    getrusage(RUSAGE_SELF, &ru);
    out->cpu_ns = (uint64_t)(ru.ru_utime.tv_sec + ru.ru_stime.tv_sec) * 1000000000ull +
                  (uint64_t)(ru.ru_utime.tv_usec + ru.ru_stime.tv_usec) * 1000ull;
    task_vm_info_data_t vm;
    mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    out->phys_bytes = task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm, &n) == KERN_SUCCESS ? vm.phys_footprint : 0;
    task_power_info_data_t pw;
    n = TASK_POWER_INFO_COUNT;
    out->wakeups = task_info(mach_task_self(), TASK_POWER_INFO, (task_info_t)&pw, &n) == KERN_SUCCESS
                       ? pw.task_interrupt_wakeups + pw.task_platform_idle_wakeups : 0;
}

RMDelta rm_delta(const RMSnapshot *a, const RMSnapshot *b) {
    RMDelta d;
    double wall = (double)(b->wall_ns - a->wall_ns) / 1e9;
    if (wall <= 0) wall = 1e-9;
    d.seconds = wall;
    d.cpu_ms = (double)(b->cpu_ns - a->cpu_ns) / 1e6;
    d.cpu_percent = d.cpu_ms / 10.0 / wall;
    d.phys_mb = (double)b->phys_bytes / (1024.0 * 1024.0);
    d.wakeups_per_sec = (double)(b->wakeups - a->wakeups) / wall;
    return d;
}
