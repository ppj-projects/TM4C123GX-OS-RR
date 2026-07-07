	AREA oscode, CODE, READONLY
	THUMB
		
	;Includes definitions required for OS_InitContextSwitcher
	INCLUDE my_Constants.s
		
    ; Import the thread control block array and pointer to running thread
	IMPORT tcbsArray
	IMPORT RunThread

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;;;; 				Initialization functions 		   ;;;;;;;;;;;;;;;;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; This function sets up the systemclock with PIOSC 16MHz
OS_InitClock	PROC
		EXPORT OS_InitClock

    ; AAPCS standard
	; Save context of caller
	PUSH {r4, LR}
	
    ; Load the SYS_CONTROL RCC register value
	LDR r0, =SYS_CONTROL
	LDR r1,[r0, #RCC]
	
	; Set OSCRC. Select PIOSC 16MHz as System clock
	BFC r1, #4, #2
	ORR r1, r1, #(1<<4)
	
	; Set BYPASS to set system clock to OSC
	BFC r1, #11, #1
	ORR r1, r1, #(1<<11)
	
	; Set USESYSDIV. Selects no division for system clock
	BFC r1, #22, #1
	ORR r1, r1, #(0<<22)
	
    ; Set changes to RCC register
	STR r1,[r0, #RCC]
	
	; Restore context of caller
	POP {r4, LR}
	BX LR
	
	ENDP

; PPJRTOS-12, PPJRTOS-13, PPJRTOS-16 - input variable numThreads implies variable number of threads/tasks
; This function initiates the stack by subtracting sp by the total number 
; of words needed for all registers. The stack location for PC is stored 
; with the threads task location. xPSR not needed.
; Input Parameters:
; r0 = numThreads (THREADSIZE)
OS_InitStack	PROC
		EXPORT OS_InitStack
			
		; Save context of caller
		PUSH {r4, LR}
		
        ;Loading the task from the tcbsArray
		LDR r1,=tcbsArray
		
		MOV r4, #0
loop	CMP r0, r4
		BEQ endloop
		SUB sp, #8 ;This is where task will be saved, in PC slot of stack
		
		;Store task from TCB to PC slot in stack
		LDR sp, [r1,#4]	;offset of 4 to reach task in TCB
		ADD r1, #8 ; assuming each data is 32 bits, 4 words in RAM each data. The next tcb[i+1] should be 8 words after task entry
		
		SUB sp, #56
		SUB r4, #1
		B loop
endloop	POP {r4, PC}

		ENDP 

; PPJRTOS-13, PPJRTOS-14 - this can take GCD of all tasks
; This function initiates SysTick, the mechanism used to perform the context switch.
; PIOSC (16MHz) is setup by default in OS_InitClock. This function is setup to use 1ms
; by default. If you wish to use 10ms, 100ms, or 1,10,100us with PIOSC, use the correct
; value from my_Constants.s for STRELOAD.
OS_InitContextSwitcher PROC
		EXPORT OS_InitContextSwitcher

    ; Push LR onto stack first
	PUSH {r4, LR}
	
	; RCC used to etsablish base clock
	; Clear ENABLE bit to disable SysTick. STCTRL
	LDR r0, =SYS_PERIPH
	LDR r1, [r0,#STCTRL]
	AND r1, r1, #0	;Clear bit 0
	STR r1, [r0, #STCTRL]
	
	; Set reload value. STRELOAD
	; Set the period of the SysTick interrupt here with predefined values in my_Constants.s, under Systick speed
	LDR r0, =SYS_PERIPH
	LDR r1, [r0,#STRELOAD]
	MOV r2, #ONE_MS
	ORR r1, r1, r2
	STR r1, [r0,#STRELOAD]
	
	; Clear timer and interrupt flag. STCURRENT
	LDR r0, =SYS_PERIPH
	LDR r1, [r0,#STCURRENT]
	ORR r1, r1, #1 ;Write any value to reset
	STR r1, [r0,#STCURRENT]
	

	; Set CLK_SRC bit to use the system clock. STCTRL
	LDR r0, =SYS_PERIPH
	LDR r1, [r0,#STCTRL]
	BFC r1, #2, #1
	ORR r1, r1, #(1<<2)
	STR r1, [r0,#STCTRL]
	
	; Set INTEN bit to enable interrupts. STCTRL
	LDR r0, =SYS_PERIPH
	LDR r1, [r0,#STCTRL]
	ORR r1, r1, #(1<<1)
	STR r1, [r0,#STCTRL]
	
	; Set SysTick priority TICK field to highest priority. SYSPRI3
	LDR r0, =SYS_PERIPH
	LDR r1, [r0,#SYSPRI3]
	ORR r1, r1, #(1<<29) ;priority 1. TICK begins at bit 29
	STR r1, [r0,#SYSPRI3]
	
	; Set ENABLE bit to reenable SysTick. STCTRL
	LDR r0, =SYS_PERIPH
	LDR r1, [r0,#STCTRL]
	ORR r1, r1, #1
	STR r1, [r0,#STCTRL]
	
	
	; Restore context of caller
	POP {r4, LR}
	BX LR
	
	ENDP
				
; This function starts the RTOS by loading the context of the first
; thread
OS_Launch PROC
		EXPORT OS_Launch

	; Get SP to the first tcb and load into SP register
	LDR r0, =RunThread
	LDR r1, [r0]
	LDR sp, [r1]
	
    ; PPJRTOS-9 - stack needs to be redesigned, and this needs to be addressed
	; Pop the context
	POP {r4-r11}
	POP {r0-r3}
	POP {r12}
	POP {r14}
	POP {r15}
	
	; Ignore xPSR (r"16", right after PC r15)
	ADD sp, sp, #4
	
	; Reenable interrupts
	BL OS_EnableInterrupts 
	
	BX LR
	
	ENDP

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;;;; 				Synch functions					   ;;;;;;;;;;;;;;;;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; PPJRTOS-6 - User applications should not have to deal with PRIMASK
; This function is used to disable interrupts. Use it for large critical sections without
; a shared resource
; Return value:
; ro = PRIMASK
OS_DisableInterrupts	PROC
		EXPORT OS_DisableInterrupts
			
	;Save context
	PUSH {r4, LR}
			
	;CPSID I
	MOVS r0, #1
	MSR PRIMASK, r0
	
	;Restore context
	POP {r4, LR}
	BX LR
	
	ENDP
	
; PPJRTOS-6 - User applications should not have to deal with PRIMASK
; This function is used to enable interrupts after disabling them. Use this when you use 
; OS_DisableInterrupts
; Input Parameters:
; ro = PRIMASK
OS_EnableInterrupts	PROC
		EXPORT OS_EnableInterrupts

	;Save context
	PUSH {r4, LR}

	;CPSIE I
	MOVS r0, #0
	MSR PRIMASK, r0
	
	;Restore context
	POP {r4, LR}
	BX LR
	
	ENDP
	
; PPJRTOS-6 - User applications should not have to deal with PRIMASK	
; This function is used to disable interrupts. Use this for critical sections that
; share resources. Start of Critical Section
; Return Value:
; r0 = PRIMASK (reenables interrupts later)
OS_CriticalSectionS	PROC
		EXPORT OS_CriticalSectionS
			
	;Save context
	PUSH {r4, LR}
		
	MRS r0, PRIMASK
	;CPSID I
	
	BL OS_DisableInterrupts
	
	;Restore context
	POP {r4, LR}
	BX LR
	
	ENDP
		
; PPJRTOS-6 - User applications should not have to deal with PRIMASK
; This function is used to enable interrpts. Use it after using OS_CriticalSection
; End of critical section
; Input Parameters:
; r0 = PRIMASK value from OS_CriticalSectionS
OS_CriticalSectionE	PROC
		EXPORT OS_CriticalSectionE
		
	;Save context
	PUSH {r4, LR}

	MSR PRIMASK, r0
	
	;Restore context
	POP {r4, LR}
	BX LR
	
	ENDP
	
;This function is used to initialize the semaphore. Pass the define value in OS.h to initialize it
;properly. They are basically the reason you are using the semaphore.
;r0 (input) = TO_COMPLETION (0), or THREAD_SYNC (1), or MAILBOX (2)
;r0 (return value) = value for semaphore
OS_SemaphoreInit	PROC
		EXPORT OS_SemaphoreInit
			
	;Save context
	PUSH {r4, LR}
			
	AND r2, r0, #3 ;Mask value so there are only 2 valid bits for 0~2
	
	TBB [pc,r2]
BranchTable
	DCB (Case_0 - BranchTable)/2 ;TO_COMPLETION
	DCB (Case_1 - BranchTable)/2 ;THREAD_SYNC
	DCB (Case_2 - BranchTable)/2 ;MAILBOX
	ALIGN
		
Case_0
	AND r0, r0, #0
	ORR r0, r0, #1
	B exit
Case_1
	AND r0, r0, #0
	ORR r0, r0, #0
	B exit
Case_2
	AND r0, r0, #0
	ORR r0, r0, #0
	B exit
	
exit ;restore context
	POP {r4, LR}
	BX LR
	
	ENDP
	
	
;This function is used to lock non-reentrant code. Use this when you need to synchronize your code
;eg. synchronize sharing resources, eg. 
;r0 (input) = the semaphore (it's basically just a counter)
OS_SemaphoreWait	PROC
		EXPORT OS_SemaphoreWait
	
	;Load value of semaphore. 
	;If it's 0, semphaore is locked and spins
	;If it's 1, sempahore is unlocked and released
	LDREX r1,[r0]
	CMP r1, #1
	
	ITTT EQ
	SUBEQ r1, #1
	STREXEQ r2,r1,[r0] ;if r2 = 0, then store succeeded. Otherwise repeat
	CMPEQ r2, #0
	
	BNE OS_SemaphoreWait
	
	BX LR
	
	ENDP

;This function is used to unlock non-reentrant code. Use this when you need to synchronize your code
;
;r0 (input) = the semaphore (its basically just a counter)
OS_SemaphoreSignal	PROC
		EXPORT OS_SemaphoreSignal
		
	;Load the counter and add 1
	LDREX r1,[r0]
	ADD r1, #1
	STREX r2, r1, [r0] ;If r2 = 0, store succeeded. Otherwise, repeat.
	CMP r2, #0
	BNE OS_SemaphoreSignal
	
	BX LR
	
	ENDP
		
	END
		