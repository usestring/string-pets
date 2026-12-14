#ifndef STRING_PETS_RESOURCE_MONITOR_H
#define STRING_PETS_RESOURCE_MONITOR_H
#include <stdint.h>

typedef struct {
    uint64_t wall_ns;     /* monotonic wall clock */
    uint64_t cpu_ns;      /* user+sys (getrusage + TASK_THREAD_TIMES_INFO for live threads) */
    uint64_t wakeups;     /* interrupt + platform idle wakeups (TASK_POWER_INFO) */
    uint64_t phys_bytes;  /* TASK_VM_INFO phys_footprint */
} RMSnapshot;

typedef struct {
    double cpu_percent;
    double cpu_ms;
    double phys_mb;
    double wakeups_per_sec;
    double seconds;
} RMDelta;

void rm_snapshot(RMSnapshot *out);
RMDelta rm_delta(const RMSnapshot *a, const RMSnapshot *b);

#endif
