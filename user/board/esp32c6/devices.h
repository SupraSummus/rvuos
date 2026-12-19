#ifndef RVUOS_USER_DEVICES_H
#define RVUOS_USER_DEVICES_H

/*
 * The devices of the ESP32-C6 the boot grants as frames from BOOT_CAP_DEVICES up,
 * in the order of DEVICE_RANGE_LIST in the kernel's board.h, as many as it lists:
 * the SAR ADC and the whole modem, read and write, whose MACs reach all RAM, see the kernel's board.h,
 * the eFuse's registers, read only,
 * the window onto flash, read and execute, which the kernel maps there from FLASH_WINDOW_FLASH in flash,
 * the ROM, read and execute, the random number generator's data register, read only,
 * the IO MUX and the GPIO matrix, read and write, the pins' functions, routes and levels,
 * HP_SYSTEM, read and write, whose SRAM_USAGE gives a bank of SRAM to the modem's dump engine,
 * UTIME, the CLINT's copy of mtime for user mode, read only,
 * and SPI2 and UART0, read and write, which the kernel resets and gives a function clock of 80 MHz:
 * SPI2 the general-purpose SPI controller, which reaches memory only by a channel of BOOT_CAP_DMA, its request DMA_REQUEST_SPI2,
 * and UART0 a serial port, at 115200 baud as it resets, on GPIO16 and GPIO17 as the ROM leaves the pins.
 * A frame maps at its own address, so a program names a register by the device's base.
 */
#define BOOT_DEVICES 12
#define BOOT_CAP_SARADC (BOOT_CAP_DEVICES + 0) /* the SAR ADC and the temperature sensor, 4 KiB */
#define BOOT_CAP_MODEM  (BOOT_CAP_DEVICES + 1) /* the modem, 64 KiB, with its MACs, which are bus masters */
#define BOOT_CAP_EFUSE  (BOOT_CAP_DEVICES + 2) /* the eFuse's registers, read only, 1 KiB */
#define BOOT_CAP_FLASH  (BOOT_CAP_DEVICES + 3) /* the window onto flash, read and execute, 1 MiB */
#define BOOT_CAP_ROM    (BOOT_CAP_DEVICES + 4) /* the ROM, read and execute, 512 KiB */
#define BOOT_CAP_RNG    (BOOT_CAP_DEVICES + 5) /* the random number generator's data, read only, 8 bytes */
#define BOOT_CAP_IO_MUX (BOOT_CAP_DEVICES + 6) /* the IO MUX, the pins' functions and pads, 4 KiB */
#define BOOT_CAP_GPIO   (BOOT_CAP_DEVICES + 7) /* the GPIO matrix, the pins' routes and levels, 4 KiB */
#define BOOT_CAP_HP_SYSTEM (BOOT_CAP_DEVICES + 8) /* HP_SYSTEM, which hands SRAM's banks to the dump engine, 4 KiB */
#define BOOT_CAP_COUNTER (BOOT_CAP_DEVICES + 9) /* UTIME, read only, 8 bytes */
#define BOOT_CAP_SPI2   (BOOT_CAP_DEVICES + 10) /* SPI2, the general-purpose SPI controller, 4 KiB */
#define BOOT_CAP_UART0  (BOOT_CAP_DEVICES + 11) /* UART0, a serial port, 4 KiB */

/* SPI2's request, as OP_DMA_END names the device a channel feeds. */
#define DMA_REQUEST_SPI2 0u

/* The further block of RAM the boot grants as an Untyped from BOOT_CAP_RAM_BLOCKS up, beside the free RAM. */
#define BOOT_RAM_BLOCKS 1
#define BOOT_CAP_MORE_RAM (BOOT_CAP_RAM_BLOCKS + 0) /* 128 KiB from 0x40820000, right below the free RAM */

#define SARADC_BASE       0x6000E000u
#define MODEM_BASE        0x600A0000u
#define BT_BB_BASE        0x600A2000u
#define I154_BASE         0x600A3000u /* the IEEE 802.15.4 MAC */
#define WIFI_BB0_BASE     0x600A7000u
#define WIFI_BB1_BASE     0x600A8000u
#define MODEM_SYSCON_BASE 0x600A9800u
#define MODEM_LPCON_BASE  0x600AF000u
#define I2C_ANA_MST_BASE  0x600AF800u /* in MODEM_LPCON's frame */
#define EFUSE_BASE        0x600B0800u
#define RNG_DATA          0x600B2808u /* LPPERI's RNG_DATA register */

/* Where BOOT_CAP_COUNTER holds the counter OP_CLOCK_READ reads; see OP_CLOCK_READ. */
#define COUNTER_OFFSET    0x0u
#define IO_MUX_BASE       0x60090000u
#define GPIO_BASE         0x60091000u
#define HP_SYSTEM_BASE    0x60095000u
#define SPI2_BASE         0x60081000u
#define UART0_BASE        0x60000000u
#define FLASH_WINDOW_BASE  0x42000000u
#define FLASH_WINDOW_FLASH 0x00210000u /* where the window's first byte lies in flash */

#endif
