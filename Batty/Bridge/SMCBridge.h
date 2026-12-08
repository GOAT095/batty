#ifndef SMCBridge_h
#define SMCBridge_h

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Reads a floating-point temperature (in °C) from an AppleSMC key (e.g. "TB0T").
/// Returns true on success and writes the temperature to `outCelsius`.
bool smc_read_temperature(const char *key, double *outCelsius);

/// Reads the highest available battery temperature sensor (TB0T, TB1T, TB2T, B0AT).
/// Returns true if at least one valid sensor reading (0..100 °C) was found.
bool smc_read_battery_temperature(double *outCelsius);

#ifdef __cplusplus
}
#endif

#endif /* SMCBridge_h */
