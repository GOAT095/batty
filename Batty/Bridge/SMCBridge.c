#include "SMCBridge.h"
#include <IOKit/IOKitLib.h>
#include <stdio.h>
#include <string.h>

#define KERNEL_INDEX_SMC 2
#define SMC_CMD_READ_BYTES 5
#define SMC_CMD_READ_KEYINFO 9

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    uint8_t dataAttributes;
} SMCKeyInfoData;

typedef struct {
    uint32_t key;
    uint8_t vers[6];
    uint16_t pLimitData;
    uint32_t pLimitData2;
    uint32_t keyInfoDataSize;
    uint32_t keyInfoDataType;
    uint8_t keyInfoDataAttributes;
    uint8_t result;
    uint8_t status;
    uint8_t data8;
    uint32_t data32;
    uint8_t bytes[32];
} SMCKeyData_t;

// Standard AppleSMC struct layout (80 bytes on arm64/x86_64)
typedef struct {
    uint32_t key;
    struct {
        uint8_t major;
        uint8_t minor;
        uint8_t build;
        uint8_t reserved[1];
        uint16_t release;
    } vers;
    struct {
        uint16_t version;
        uint16_t length;
        uint32_t cpuPLimit;
        uint32_t gpuPLimit;
        uint32_t memPLimit;
    } pLimitData;
    SMCKeyInfoData keyInfo;
    uint8_t result;
    uint8_t status;
    uint8_t data8;
    uint32_t data32;
    uint8_t bytes[32];
} SMCParamStruct;

static uint32_t str_to_fourcc(const char *str) {
    return ((uint32_t)(uint8_t)str[0] << 24) |
           ((uint32_t)(uint8_t)str[1] << 16) |
           ((uint32_t)(uint8_t)str[2] << 8) |
           ((uint32_t)(uint8_t)str[3]);
}

static io_connect_t open_smc(void) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!service) {
        return IO_OBJECT_NULL;
    }
    io_connect_t conn = IO_OBJECT_NULL;
    kern_return_t kr = IOServiceOpen(service, mach_task_self(), 0, &conn);
    IOObjectRelease(service);
    if (kr != kIOReturnSuccess) {
        return IO_OBJECT_NULL;
    }
    return conn;
}

static double decode_smc_float(uint32_t dataType, const uint8_t *bytes, uint32_t size) {
    // 'flt ' (0x666c7420) - IEEE 754 float (little-endian on Apple Silicon)
    if (dataType == 0x666c7420 && size == 4) {
        float val = 0.0f;
        memcpy(&val, bytes, 4);
        return (double)val;
    }
    // 'sp78' (0x73703738) - signed fixed-point 7.8 big-endian
    if (dataType == 0x73703738 && size == 2) {
        int16_t raw = (int16_t)((bytes[0] << 8) | bytes[1]);
        return (double)raw / 256.0;
    }
    // 'sp87' (0x73703837)
    if (dataType == 0x73703837 && size == 2) {
        int16_t raw = (int16_t)((bytes[0] << 8) | bytes[1]);
        return (double)raw / 128.0;
    }
    return -999.0;
}

bool smc_read_temperature(const char *key, double *outCelsius) {
    if (!key || strlen(key) != 4 || !outCelsius) {
        return false;
    }
    io_connect_t conn = open_smc();
    if (conn == IO_OBJECT_NULL) {
        return false;
    }

    SMCParamStruct input;
    SMCParamStruct output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = str_to_fourcc(key);
    input.data8 = SMC_CMD_READ_KEYINFO;

    size_t outputSize = sizeof(output);
    kern_return_t kr = IOConnectCallStructMethod(conn, KERNEL_INDEX_SMC, &input, sizeof(input), &output, &outputSize);
    if (kr != kIOReturnSuccess || output.result != 0 || output.keyInfo.dataSize == 0) {
        IOServiceClose(conn);
        return false;
    }

    SMCKeyInfoData keyInfo = output.keyInfo;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    input.key = str_to_fourcc(key);
    input.keyInfo.dataSize = keyInfo.dataSize;
    input.data8 = SMC_CMD_READ_BYTES;

    outputSize = sizeof(output);
    kr = IOConnectCallStructMethod(conn, KERNEL_INDEX_SMC, &input, sizeof(input), &output, &outputSize);
    IOServiceClose(conn);

    if (kr != kIOReturnSuccess || output.result != 0) {
        return false;
    }

    double temp = decode_smc_float(keyInfo.dataType, output.bytes, keyInfo.dataSize);
    if (temp < -20.0 || temp > 120.0) {
        return false;
    }
    *outCelsius = temp;
    return true;
}

bool smc_read_battery_temperature(double *outCelsius) {
    if (!outCelsius) return false;
    const char *keys[] = {"TB0T", "TB1T", "TB2T", "B0AT"};
    double maxTemp = -999.0;
    bool found = false;
    for (int i = 0; i < 4; i++) {
        double t = 0.0;
        if (smc_read_temperature(keys[i], &t)) {
            if (!found || t > maxTemp) {
                maxTemp = t;
                found = true;
            }
        }
    }
    if (found) {
        *outCelsius = maxTemp;
    }
    return found;
}
