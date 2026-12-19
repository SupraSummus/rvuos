#ifndef RVUOS_BOARD_H
#define RVUOS_BOARD_H

/*
 * ESP32-C6: where RAM, flash and the root task lie, and which devices it has.
 * Included through layout.h, which the linker scripts read as well.
 *
 * The ROM boots from flash: it loads the kernel, behind Espressif's header at the flash's start, into SRAM
 * and enters it at RAM_BASE in machine mode; see DESIGN.md, "Boards".
 * The 512 KiB of HP SRAM answer at one address for code and data.
 * The kernel owns [RAM_BASE, KLOG_BASE) and its log above it.
 * The root task's memory follows, one block holding its data region and the boot pool its kernel objects live in;
 * its code and input lie in flash, see FLASH_IMAGE_BASE.
 * The upper half of RAM is handed to the root task as free RAM, and the quarter below it as a further block.
 * Each is a block aligned to its own size; what lies in none of them is left unused.
 */
#define RAM_BASE       U32(0x40800000)
#define RAM_SIZE       U32(0x00080000)
#define KLOG_BASE      U32(0x4080F000)
#define ROOT_RAM_BASE  U32(0x40810000)
#define ROOT_RAM_SIZE  U32(0x00010000)
#define USER_DATA_BASE U32(0x40810000)
#define USER_DATA_SIZE U32(0x00008000)
#define BOOT_POOL_BASE U32(0x40818000)
#define FREE_RAM_BASE  U32(0x40840000)
#define FREE_RAM_SIZE  U32(0x00040000)
/* The further block of RAM, which the boot grants as an Untyped from BOOT_CAP_RAM_BLOCKS up; see boot.c. */
#define BOOT_RAM_BLOCKS 1
#define RAM_BLOCK_LIST { U32(0x40820000), U32(0x00020000), RIGHT_ALL },

/*
 * The flash, 4 MiB on the XIAO ESP32-C6, whose first MiB the MMU shows page for page from FLASH_IMAGE_BASE.
 * It holds the image: at 0 the kernel, which the ROM loads into RAM, behind Espressif's header,
 * from USER_CODE_FLASH the root task's code region, read and execute, which runs from flash,
 * and at INPUT_FLASH its input region, read only, which tools/esp32c6-run.py writes a configuration into.
 * The MMU maps 64 KiB pages, which the kernel's board_init sets before the root task runs; see board.c.
 * A program that would rather run from RAM copies itself there; the kernel runs from RAM,
 * since every trap would otherwise take its code from the cache, where a program's own code from flash competes.
 */
#define FLASH_BOOT        U32(0x00000000)
#define FLASH_IMAGE_BASE  U32(0x42800000)
#define FLASH_IMAGE_SIZE  U32(0x00100000)
#define USER_CODE_FLASH   U32(0x00040000)
#define USER_CODE_BASE    (FLASH_IMAGE_BASE + USER_CODE_FLASH)
#define USER_CODE_SIZE    U32(0x00040000)
#define INPUT_FLASH       U32(0x00080000)
#define INPUT_BASE        (FLASH_IMAGE_BASE + INPUT_FLASH)
#define INPUT_SIZE        U32(0x00001000)

/*
 * A misaligned store checks its second word for reading unless a store follows it,
 * so it writes into a read-only region that begins where a writable one ends.
 * The install keeps such regions apart; see DESIGN.md, "Boards".
 */
#define PMP_SPLIT_STORE_AS_READ 1

/*
 * A process keeps the performance counter's three CSRs, mpcer, mpcmr and mpccr, across other processes' turns,
 * which user mode writes as 0x800 to 0x802; see board_user_csrs_switch in board.c.
 */
#define BOARD_PROCESS_CSRS 3

/* Every pmpcfg field lies as the privileged specification lays it out; see RP2350's board.h. */
#define PMP_CFG_RX_TRANSPOSED 0

/* The probe finds the grain, so the board adds nothing to it; see RP2350's board.h. */
#define PMP_GRAIN_MIN U32(4)

/*
 * The console: the USB Serial/JTAG controller,
 * which the host sees as a CDC-ACM serial port on the chip's own USB connector.
 * It is the root task's, granted as BOOT_CAP_UART with its line;
 * the kernel writes it only from khalt, see halt.c.
 */
#define UART_BASE U32(0x6000F000)
#define UART_SIZE U32(0x100)

/*
 * The machine timer, the mtime and mtimecmp of Espressif's CLINT at 0x20001800; see clint.h.
 * timer.c starts it with a control word beside them.
 */
#define CLINT_MTIME    U32(0x20001808)
#define CLINT_MTIMECMP U32(0x20001810)

/*
 * The window onto flash: FLASH_WINDOW_SIZE bytes of it from FLASH_WINDOW_FLASH,
 * which board.c maps through the cache at FLASH_WINDOW_BASE,
 * for a program too large for SRAM, such as the Wi-Fi system's driver, to run from.
 * It lies past the image's MiB.
 */
#define FLASH_WINDOW_BASE  U32(0x42000000)
#define FLASH_WINDOW_SIZE  U32(0x00100000)
#define FLASH_WINDOW_FLASH U32(0x00210000)

/*
 * The devices the boot grants as frames from BOOT_CAP_DEVICES up, in this order;
 * user/board/esp32c6/devices.h names their slots.
 * The SAR ADC with the temperature sensor, which board.c takes out of reset,
 * the whole modem in one frame, since a process has too few regions for its blocks one by one,
 * the eFuse, read only so that no program burns a fuse,
 * the window onto flash and the ROM, read and execute,
 * the random number generator's data register, read only, in the smallest block that holds it,
 * eight bytes of LPPERI's: the rest of LPPERI reaches the LP domain's clocks and resets,
 * and the IO MUX and the GPIO matrix, the pins, for a program to set as its board wires them,
 * the flash's among them, so that whoever holds the IO MUX can cut the flash off,
 * HP_SYSTEM, whose SRAM_USAGE hands a bank of SRAM to the modem's dump engine, which then writes it,
 * UTIME, the CLINT's copy of mtime for user mode, read only, for a program to read the counter with no call,
 * SPI2, the general-purpose SPI controller, and UART0, each read and write, which board.c resets and gives 80 MHz:
 * SPI2 reaches memory only through the GDMA and UART0 only through UHCI, neither of them listed,
 * so neither is a bus master to whoever holds it.
 * PCR, PMU and the LP domain stay the kernel's: they reach the whole chip's clocks, power and resets.
 * The modem's two MACs, Wi-Fi's and 802.15.4's, are bus masters, which nothing confines,
 * so whoever holds the modem reaches all RAM; see DESIGN.md, open decision 13.
 * The dump engine is the modem's too, and whoever holds HP_SYSTEM as well can give it any bank, the kernel's too.
 */
#define BOOT_DEVICES 12
#define DEVICE_RANGE_LIST                                       \
    { U32(0x6000E000), U32(0x00001000), RIGHT_R | RIGHT_W },    \
    { U32(0x600A0000), U32(0x00010000), RIGHT_R | RIGHT_W },    \
    { U32(0x600B0800), U32(0x00000400), RIGHT_R },             \
    { FLASH_WINDOW_BASE, FLASH_WINDOW_SIZE, RIGHT_R | RIGHT_X }, \
    { U32(0x40000000), U32(0x00080000), RIGHT_R | RIGHT_X },    \
    { U32(0x600B2808), U32(0x00000008), RIGHT_R },             \
    { U32(0x60090000), U32(0x00001000), RIGHT_R | RIGHT_W },    \
    { U32(0x60091000), U32(0x00001000), RIGHT_R | RIGHT_W },    \
    { U32(0x60095000), U32(0x00001000), RIGHT_R | RIGHT_W },    \
    { U32(0x20001c08), U32(0x00000008), RIGHT_R },             \
    { U32(0x60081000), U32(0x00001000), RIGHT_R | RIGHT_W },    \
    { U32(0x60000000), U32(0x00001000), RIGHT_R | RIGHT_W },

/*
 * The DMA controller: the GDMA's three transmit channels, each reading memory into a device, SPI2 the one listed,
 * whose request is 0; a transfer is whole words, and at most DMA_DESCRIPTORS of the GDMA's 4092-byte descriptors long.
 * The C6's is the GDMA's first version, with no window onto memory. See esp32/dma.c.
 */
#define DMA_FIRST        0u
#define DMA_CHANNELS     3u
#define DMA_GRAIN        4u
#define DMA_DESCRIPTORS  8u
#define DMA_MOST         (DMA_DESCRIPTORS * 4092u)
#define GDMA_V2          0
#define GDMA_PCR_CONF    U32(0x600960BC)
#define GDMA_DEVICE_LIST { 0u, U32(0x60081000), U32(0x00001000) },

/*
 * Interrupt line identifiers lie below IRQ_LINES; see irq.h.
 * A line is an interrupt matrix source, numbered as in Espressif's soc/interrupts.h, plus one;
 * the chip has 77 sources.
 * Line 0 is the kernel's log, see klog.h, so source 0, the Wi-Fi MAC's, is line 1.
 */
#define IRQ_LINES 78

/*
 * The CPU interrupt every source is routed to while it is unmasked,
 * and so the mcause, and the mie and mip bit, of the core's interrupt from the matrix.
 * Espressif reserves 1 for Wi-Fi and 3, 4 and 7 for the CLINT, and 6 is never raised.
 */
#define IRQ_EXT_CAUSE 2

#endif
