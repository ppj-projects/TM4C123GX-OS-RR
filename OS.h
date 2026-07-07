#ifndef OS_H
#define OS_H

//to use uint32_t
#include <stdint.h>

// PPJRTOS-13, PPJRTOS-16
// This constant simplifies the RTOS task adding capability, which is tied to these
// tasks. Determine a maximum thread size and then update the name to whatever meets 
// the design change (MAX_NUM_THREADS, etc)
#define THREADSIZE 3

// PPJRTOS-5
// Prepend names so it's obvious this belongs to the semaphore API, or create a struct
// to hold these. Design and update as needed
// Semaphore lock values
#define TO_COMPLETION 0 //When a thread needs to finish to completion 
#define THREAD_SYNC 1		//When 2 threads need to be synched (done in specific order)
#define MAILBOX 2				//When you have producer & consumer threads. 

// Importing OS core functions

// Initialize the clock used by the OS
extern void OS_InitClock(void);

// PPJRTOS-9
// Initialize the stack for each thread
// number_threads - number of threads to initialize
extern void OS_InitStack(int number_threads);

// PPJRTOS-11, PPJRTOS-9
// This API needs a function name update
// Initializes the context switcher
extern void OS_InitContextSwitcher(void);

// Launches the OS
extern void OS_Launch(void);

// PPJRTOS-6 - These are set as void, but return the PRIMASK. Users should not have to deal with PRIMASKS
// Consider hiding these, as these are low level, internal OS functions that should not 
// be accessed by the application
extern void OS_DisableInterrupts(void);
extern void OS_EnableInterrupts(void);

// PPJRTOS-4, PPJRTOS-6
// This may also be an interal OS function that shouldn't be exposed because it returns 
// the primask. Investigate. Also update signature as needed. Investigate use cases
// Update the name so it makes more sense as well (The S at the end doesn't make very much sense)
// Disables interrupt-driven tasks to protect shared resources
// Returns PRIMASK
extern int32_t OS_CriticalSectionS(void);

// PPJRTOS-4, PPJRTOS-6
// This may also be an interal OS function that shouldn't be exposed because it returns 
// the primask. Investigate. Also update signature as needed. Investigate use cases
// Update the name so it makes more sense as well (The S at the end doesn't make very much sense)
// Disables interrupt-driven tasks to protect shared resources
// tBit - takes the previous PRIMASK returned by OS_CriticalSectionS
extern void OS_CriticalSectionE(int32_t tBit);

// PPJRTOS-5
// Prepend names so it's obvious this belongs to the semaphore API, or create a struct
// to hold these. Design and update as needed
// Creates a semaphore to lock out threads sharing a common resource
// semType - A semaphore lock. Choosen depending on the use case
extern int32_t OS_SemaphoreInit(int32_t semType);
extern void OS_SemaphoreWait(int32_t sem);
extern void OS_SemaphoreSignal(int32_t sem);

// PPJRTOS-12, PPJRTOS-9
// This function conflicts with OS_InitStack. Investigate
// Initializes the TCB for each task
void OS_InitTCB(void (*tasks)(void));

// PPJRTOS-4
// Update the name. RR stands for roundrobin, but this implies other tasks are scheduled 
// in a similar way. Update name to either make it clearer this is for round robin and
// create a new scheduler (out of scope of PPJRTOS-1), or remove the RR and make it clear
// this initializes the scheduler
// Initializes the scheduler for the OS
void OS_InitScheduler_RR(void);

// PPJRTOS-4, PPJRTOS-6
// This seems like another internal OS function that should not be called by the application
// The name is too similar to OS_InitScheduler_RR, and it's use isn't obvious. Redesign and
// rename
// This is the OS scheduler. This is a simple Round Robin scheduler that moves
// to the next tcb
void OS_Scheduler_RR(void);

#endif
