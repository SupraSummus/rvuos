#ifndef RVUOS_HOST_HARNESS_H
#define RVUOS_HOST_HARNESS_H

/*
 * Shared state of the host build: the simulated machine
 * and the layout the harness boots the kernel with.
 */

#include <setjmp.h>
#include <stdbool.h>
#include <stdint.h>

#include "kernel.h"
#include "object.h"
#include "pmp.h"
#include "rvuos/replay.h"
#include "sched.h"

/* khalt() longjmps here, and so does host_violated() when isolated. */
extern jmp_buf host_halt_jmp;
extern int host_halt_code;

/* Print kernel console output. */
extern bool host_verbose;

/*
 * Replay each input as if it ran alone; see host/fuzz.c.
 * After each the harness prints HOST_INPUT_END on a line of its own.
 */
extern bool host_isolated;
#define HOST_INPUT_END "isolated: end of input"

/*
 * End the input after an invariant report:
 * the run too, as libFuzzer needs to see a failure, unless isolated.
 */
__attribute__((noreturn)) void host_violated(void);

/* Reset the machine and boot the root task as the replay driver sees it. */
struct thread *host_boot(void);

/* Perform one system call on the current thread. Returns the status. */
uint32_t host_syscall(const struct replay_record *c);

/*
 * Deliver one event: pass the record to the thread it names
 * the way the replay driver does, then perform it.
 * A driver thread the processor comes to that could not run faults, see host_driver_alive,
 * and the next goes on with the records;
 * one that stands at a record it has yet to make, see host_run_on, makes it first.
 */
void host_event(const struct replay_record *c);

/* The running thread faults with this mcause, as the trap would have it. */
void host_fault(uint32_t cause);

/*
 * The records are done: the driver's last instruction is a breakpoint,
 * which every driver thread that runs from here on makes, one that could not run faulting before it,
 * until the kernel has nothing left to run and halts. Does not return.
 */
__attribute__((noreturn)) void host_end(void);

/*
 * True while the running driver thread could run on real hardware up to its next call:
 * its process maps the driver's code read-execute and its data read-write,
 * and the UART and the log read-write if it drains the log first,
 * as it does after each record it performs.
 * On QEMU the driver faults as soon as this stops holding;
 * the host has no instruction fetch to fault, so it checks instead,
 * and makes the thread fault at the first false, as QEMU would.
 */
bool host_driver_alive(void);

/*
 * What there is of each unit a paid loop counts in, over every object of every pool:
 * a node is a filled slot or a pool's own node, a link a node below another,
 * an object an object, and a waiter a thread waiting.
 */
enum { UNIT_NODE, UNIT_LINK, UNIT_OBJECT, UNIT_WAITER, UNITS };
void host_units(unsigned out[UNITS]);

/*
 * Around each call, or fault, of a thread, the running one, or a walker whose step another's call pays:
 * note the state before it, then check what it changed
 * against what the thread that made it held; see host/history.c.
 */
void history_begin(const struct thread *by, bool call);
void history_end(void);
/* A walk took a step within the call. */
void history_step(void);

/*
 * Around each call, or fault: write the state of the derivation tree before it and after it,
 * for the model to check; see host/model.c. They do nothing until model_open names the file,
 * and model_end nothing but once after each model_begin.
 */
void model_open(const char *path);
void model_begin(const struct thread *by, bool call);
void model_end(void);
/* The step under way ends in an invariant report. */
void model_report(void);
/* The records of an input begin; see host/model.c. */
void model_start(void);
/* The driver's thread an actor number names, NULL for none. */
const struct thread *host_actor_thread(unsigned actor);

#ifdef RVUOS_WORK
/*
 * Around each call in the harness fuzz-work: count its loops, then check their claims;
 * work_count counts the units anew within the call, for a step it pays of a walk.
 */
void work_begin(void);
void work_count(void);
void work_end(void);
/* intr_pending was asked: a paid loop may step again. */
void work_ask(void);
void *work_memset(void *dst, int c, size_t n);
void *work_memcpy(void *dst, const void *src, size_t n);
/* Forget the frames a halt or an isolated report left open; see host_boot. */
void work_reset(void);
#endif

#endif
