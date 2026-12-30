/*---------------------------------------------------------*\
| HyperXOrigins2_1800ControllerDetect.cpp                   |
|                                                           |
|   Driver for HyperX Origins 2 1800 keyboards              |
|   Based on the Origins 2 65 driver by Ricardo Amorim      |
|                                                           |
|   This file is part of the OpenRGB project                |
|   SPDX-License-Identifier: GPL-2.0-or-later               |
\*---------------------------------------------------------*/

#include <hidapi.h>
#include "DetectionManager.h"
#include "HyperXOrigins2_1800Controller.h"
#include "RGBController_HyperXOrigins2_1800.h"

/*---------------------------------------------------------*\
| HyperX keyboard vendor and product IDs (HP)               |
\*---------------------------------------------------------*/
#define HP_KEYBOARD_VID                             0x03F0
#define HYPERX_ORIGINS_2_1800_HP_PID                0x0AC2

DetectedControllers DetectHyperXOrigins2_1800(hid_device_info* info, const std::string& name)
{
    DetectedControllers detected_controllers;
    hid_device*         dev;

    dev = hid_open_path(info->path);

    if(dev)
    {
        HyperXOrigins2_1800Controller* controller = new HyperXOrigins2_1800Controller(dev, info->path, name);
        RGBController_HyperXOrigins2_1800* rgb_controller = new RGBController_HyperXOrigins2_1800(controller);

        detected_controllers.push_back(rgb_controller);
    }

    return(detected_controllers);
}

REGISTER_HID_DETECTOR_I("HyperX Origins 2 1800 (HP)", DetectHyperXOrigins2_1800, HP_KEYBOARD_VID, HYPERX_ORIGINS_2_1800_HP_PID, 3);
