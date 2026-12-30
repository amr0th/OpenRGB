/*---------------------------------------------------------*\
| RGBController_HyperXOrigins2_1800.cpp                     |
|                                                           |
|   RGBController for HyperX Origins 2 1800 keyboard        |
|   Based on the Origins 2 65 driver by Ricardo Amorim      |
|                                                           |
|   This file is part of the OpenRGB project                |
|   SPDX-License-Identifier: GPL-2.0-or-later               |
\*---------------------------------------------------------*/

#include "RGBControllerKeyNames.h"
#include "RGBController_HyperXOrigins2_1800.h"

using namespace std::chrono_literals;

/**------------------------------------------------------------------*\
    @name HyperX Origins 2 1800
    @category Keyboard
    @type USB
    @save :x:
    @direct :white_check_mark:
    @effects :x:
    @detectors DetectHyperXOrigins2_1800
    @comment
\*-------------------------------------------------------------------*/

RGBController_HyperXOrigins2_1800::RGBController_HyperXOrigins2_1800(HyperXOrigins2_1800Controller* controller_ptr)
{
    controller          = controller_ptr;

    name                = controller->GetNameString();
    vendor              = "HyperX";
    type                = DEVICE_TYPE_KEYBOARD;
    description         = "HyperX Origins 2 1800 Device";
    location            = controller->GetDeviceLocation();
    serial              = controller->GetSerialString();

    mode Direct;
    Direct.name         = "Direct";
    Direct.value        = 0xFFFF;
    Direct.flags        = MODE_FLAG_HAS_PER_LED_COLOR;
    Direct.color_mode   = MODE_COLORS_PER_LED;
    modes.push_back(Direct);

    SetupZones();

    /*-----------------------------------------------------*\
    | The keyboard returns to its own effect about 2 seconds|
    | after the last frame, so keep sending the colors      |
    \*-----------------------------------------------------*/
    last_update_time        = std::chrono::steady_clock::now();
    keepalive_thread_run    = true;
    keepalive_thread        = new std::thread(&RGBController_HyperXOrigins2_1800::KeepaliveThread, this);
}

RGBController_HyperXOrigins2_1800::~RGBController_HyperXOrigins2_1800()
{
    Shutdown();

    keepalive_thread_run = false;
    keepalive_thread->join();
    delete keepalive_thread;

    delete controller;
}

void RGBController_HyperXOrigins2_1800::SetupZones()
{
    zone new_zone;
    new_zone.name       = ZONE_EN_KEYBOARD;
    new_zone.type       = ZONE_TYPE_LINEAR;
    new_zone.leds_min   = HYPERX_ORIGINS_2_1800_LED_COUNT;
    new_zone.leds_max   = HYPERX_ORIGINS_2_1800_LED_COUNT;
    new_zone.leds_count = HYPERX_ORIGINS_2_1800_LED_COUNT;
    zones.push_back(new_zone);

    for(unsigned int led_idx = 0; led_idx < HYPERX_ORIGINS_2_1800_LED_COUNT; led_idx++)
    {
        led new_led;
        new_led.name = "Keyboard LED " + std::to_string(led_idx);
        leds.push_back(new_led);
    }

    SetupColors();
}

void RGBController_HyperXOrigins2_1800::DeviceUpdateLEDs()
{
    last_update_time = std::chrono::steady_clock::now();

    controller->SetLEDsDirect(colors);
}

void RGBController_HyperXOrigins2_1800::DeviceUpdateZoneLEDs(int /*zone*/)
{
    DeviceUpdateLEDs();
}

void RGBController_HyperXOrigins2_1800::DeviceUpdateSingleLED(int /*led*/)
{
    DeviceUpdateLEDs();
}

void RGBController_HyperXOrigins2_1800::DeviceUpdateMode()
{
    DeviceUpdateLEDs();
}

void RGBController_HyperXOrigins2_1800::KeepaliveThread()
{
    while(keepalive_thread_run.load())
    {
        if((std::chrono::steady_clock::now() - last_update_time) > 500ms)
        {
            UpdateLEDsInternal();
        }

        std::this_thread::sleep_for(50ms);
    }
}
