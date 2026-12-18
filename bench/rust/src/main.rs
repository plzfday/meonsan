#![no_std]
#![no_main]

use core::ffi::{c_char, c_void, CStr};
use core::ptr::null;

type CFTypeRef = *const c_void;

const UTF8: u32 = 0x0800_0100;
const CF_NUMBER_SINT64: isize = 4;
const NOTE_ALERT_LEVEL: usize = 1;
const IDLE_SKIP_NS: i64 = 300 * 1_000_000_000;
const SHOW_SECS: f64 = 20.0;

const HEADER: &CStr = c"먼 산 볼 시간";
const MESSAGE: &CStr = c"20초 동안 6m 이상 떨어진 곳을 바라보세요.\n이 창은 20초 뒤에 저절로 닫힙니다.";

#[link(name = "CoreFoundation", kind = "framework")]
extern "C" {
    fn CFStringCreateWithCString(alloc: CFTypeRef, s: *const c_char, encoding: u32) -> CFTypeRef;
    fn CFNumberGetValue(number: CFTypeRef, kind: isize, out: *mut c_void) -> u8;
    fn CFUserNotificationDisplayNotice(
        timeout: f64,
        flags: usize,
        icon: CFTypeRef,
        sound: CFTypeRef,
        localization: CFTypeRef,
        header: CFTypeRef,
        message: CFTypeRef,
        button: CFTypeRef,
    ) -> i32;
}

#[link(name = "IOKit", kind = "framework")]
extern "C" {
    fn IOServiceMatching(name: *const c_char) -> CFTypeRef;
    fn IOServiceGetMatchingService(main_port: u32, matching: CFTypeRef) -> u32;
    fn IORegistryEntryCreateCFProperty(entry: u32, key: CFTypeRef, alloc: CFTypeRef, options: u32) -> CFTypeRef;
}

#[link(name = "System")]
extern "C" {}

unsafe fn cfstr(s: &CStr) -> CFTypeRef {
    CFStringCreateWithCString(null(), s.as_ptr(), UTF8)
}

/// None when the HID idle counter is unavailable; the caller then shows the notice anyway.
unsafe fn idle_ns() -> Option<i64> {
    let hid = IOServiceGetMatchingService(0, IOServiceMatching(c"IOHIDSystem".as_ptr()));
    if hid == 0 {
        return None;
    }
    let number = IORegistryEntryCreateCFProperty(hid, cfstr(c"HIDIdleTime"), null(), 0);
    if number.is_null() {
        return None;
    }
    let mut ns: i64 = 0;
    CFNumberGetValue(number, CF_NUMBER_SINT64, &mut ns as *mut i64 as *mut c_void);
    Some(ns)
}

#[no_mangle]
pub extern "C" fn main(_argc: i32, _argv: *const *const c_char) -> i32 {
    unsafe {
        if idle_ns().is_some_and(|ns| ns >= IDLE_SKIP_NS) {
            return 0;
        }
        CFUserNotificationDisplayNotice(
            SHOW_SECS,
            NOTE_ALERT_LEVEL,
            null(),
            null(),
            null(),
            cfstr(HEADER),
            cfstr(MESSAGE),
            null(),
        );
    }
    0
}

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    loop {}
}
