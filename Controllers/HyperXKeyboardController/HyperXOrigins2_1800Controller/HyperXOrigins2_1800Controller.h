/*---------------------------------------------------------*\
| HyperXOrigins2_1800Controller.h                           |
|                                                           |
|   Driver for HyperX Origins 2 1800 keyboard               |
|   Based on the Origins 2 65 driver by Ricardo Amorim      |
|                                                           |
|   This file is part of the OpenRGB project                |
|   SPDX-License-Identifier: GPL-2.0-or-later               |
\*---------------------------------------------------------*/

#pragma once

#include <string>
#include <hidapi.h>
#include "RGBController.h"

/*---------------------------------------------------------*\
| The keyboard takes 6 packets of 20 colors and rejects any |
| further packet                                            |
\*---------------------------------------------------------*/
#define HYPERX_ORIGINS_2_1800_REPORT_SIZE               64
#define HYPERX_ORIGINS_2_1800_PACKET_COUNT              6
#define HYPERX_ORIGINS_2_1800_LED_COUNT                 120

class HyperXOrigins2_1800Controller
{
public:
    HyperXOrigins2_1800Controller(hid_device* dev_handle, const char* path, std::string dev_name);
    ~HyperXOrigins2_1800Controller();

    std::string     GetDeviceLocation();
    std::string     GetNameString();
    std::string     GetSerialString();

    void SetLEDsDirect(std::vector<RGBColor> colors);

private:
    hid_device*             dev;
    std::string             location;
    std::string             name;

    void    SendDirectInitialization();
    void    SendDirectColorPacket
                (
                RGBColor*       color_data,
                unsigned int    color_count,
                unsigned int    seq
                );
};
