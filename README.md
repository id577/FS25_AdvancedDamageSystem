# Advanced Damage System (FS25)

**Advanced Damage System (ADS)** completely reworks the standard vehicle damage and maintenance system in **Farming Simulator 25**, turning fleet ownership into a meaningful part of gameplay. Instead of a single generic damage bar and instant one-click fixes, every machine is simulated across individual systems and components — engine, transmission, hydraulics, cooling, fuel, electrical, chassis, and working units.

A machine's reliability depends directly on how you operate and care for it. Load, operating temperatures, dust and debris buildup, driving habits, weather exposure, and timely servicing all have real consequences. Problems reveal themselves through gauges, sounds, visual cues, and diagnostics — rewarding attentive operators who catch wear early and plan maintenance before a breakdown disrupts the season.

ADS is built around **depth without mandatory tedium**: you choose how hands-on you want to be. Perform daily pre-shift inspections, grease moving parts, blow out radiators, change fluids and filters, jump-start batteries, or diagnose and repair components yourself with physical tools — or leave the work to a dealer, mobile, or farm workshop, planning around real service times, parts quality, and budget.

See all the new ADS features in action in the latest showcase.

[![Watch the Advanced Damage System showcase on YouTube](https://i.ytimg.com/vi/QdEzOHx8uJY/hqdefault.jpg)](https://www.youtube.com/watch?v=QdEzOHx8uJY)

## Open Source & Community-Driven Development

Advanced Damage System is an open-source project released under the **GNU GPLv3** license.

**[Read the contribution guide](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/CONTRIBUTING.md)** to claim a task, propose a mechanic, or submit a pull request to `dev`. First-time contributors and players using AI tools are welcome. If you have a major change in mind, discuss it in an issue before investing time in implementation.

The `dev` branch includes architectural and design guidelines ([`AGENTS.md`](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/AGENTS.md)) along with automated tests so that both developers and AI-assisted contributors can follow the mod's philosophy and codebase conventions. Whether you contribute code, translations, balance feedback, or bug reports, you can help shape the future of ADS.

<table>
<tr>
<td width="65%" valign="top">

> [!WARNING]
> **IMPORTANT WARNING**
>
> * This mod is under active development. Features are subject to change, and bugs may occur.
> * Use at your own risk. The author is not responsible for any potential issues with your savegame or game. It is strongly recommended to back up your saves before updating.

</td>
<td width="35%" align="center" valign="top">
<img width="512" height="512" alt="icon_ads" src="https://github.com/user-attachments/assets/b8b3fb18-47ee-425e-9710-974711911543" />
</tr>
</table>

# Acknowledgements

A huge thank you to **[Frvetz](https://github.com/Frvetz)**, creator of the *Realistic Damage System* mod for FS22, for permission to build on ideas from his mod and for his support during the early stages of development.

Special thanks to **[Saibotsu](https://github.com/Saibotsu)** ([The Mod Workshop](https://www.youtube.com/@TheModWorkshop)) for extensive balance testing, helpful feedback, and ongoing support throughout development.

Original multiplayer layer by **[Squallqt](https://github.com/Squallqt)**.

A big thank you to **Derwen Modding** for testing the early builds.

And thank you to all community contributors, translators, and testers who help improve ADS through Pull Requests, localizations, bug reports, and ideas.

# Quick Start

If you do not want to read the full guide below right away, but still want to play with ADS comfortably without constant breakdowns and unnecessary frustration, follow these four simple rules:

1. **Configure the mod to match your playstyle.**  
   Open the ADS settings (the ADS tab in the shop menu opened with `P`) and dial in a pace that suits your save:
   - **Estimated Component Lifespan:** Sets the base service life of vehicle components in operating hours under normal operation without additional wear factors (default: `100 h`). Increase it for slower wear, or lower it for a harsher pace.
   - **Consumables Wear Multiplier:** Scales how fast fluids and filters wear out (`200%` wears twice as fast; `50%` wears half as fast). The default service interval on new vehicles scales proportionally (around `5 operating hours` at `100%`).
   - **Recalculating existing vehicles after changing settings:** When ADS is first added to an existing save, vehicles are initialized using the default settings (`100 h` lifespan). For example, if a tractor already has `50` operating hours, raising the lifespan to `1000` or `10000` hours later will still leave it roughly half worn until recalculated. After changing lifespan or consumables wear settings, click **Reinitialize ADS Vehicles → Recalculate Condition** and **Scale Service Intervals → Scale intervals** in ADS settings to bring your existing fleet in line with your new settings.
   - **Important note on the Service Interval:** The service interval counter is **only a scheduled maintenance reminder**. Changing or resetting it has no physical effect whatsoever — it does not alter wear rates, consumable condition, or breakdown risk.
   - **Depth of participation:** In ADS settings you can also enable simplified fluid draining and filter/battery removal, adjust evacuation speed, and tweak other gameplay options. If you prefer not to service machines manually, you can always leave the work to a workshop. Built-in tutorial hints will guide you through the mechanics as you play.

2. **Replace all consumables and filters on time.**  
   Keep up with every fluid (engine oil, transmission/hydraulic oil, coolant) and make sure to replace **all filters** on time (oil, fuel, hydraulic, and air filters). Their wear rate depends not only on operating hours, but also on **consumable quality** and **operating conditions** (overheating, heavy loads, dust, etc.). You can check typical replacement intervals and scopes in the **workshop maintenance packages** (Basic, Seasonal, and Full service) as well as in inspection tooltips. Service can be done at a dealer, mobile, or farm workshop — or manually using tools.

3. **Inspect and prepare your machines before work.**  
   Before heading into the field, run a quick pre-shift inspection (hold `R` near the vehicle, or left-click the bare-hand inspection marker; `Shift+R` hides or shows markers). Check fluid levels, radiator and air intake clogging, filters, and lubrication state. Regularly blow out the radiator and air intake (using an `Air Compressor`, an onboard blow gun, or a reversible fan) and lubricate points that require grease with a `Grease Gun`.

4. **Operate your equipment responsibly.**  
   Let the engine and transmission warm up before heavy work, keep an eye on temperatures and dashboard gauges, and avoid overloading, excessive wheel slip, lugging, high-speed driving over rough terrain, or running low on oil. As a general rule: if something would harm a machine in real life, it harms it in ADS too.

# Key Features
- **Component-Level Wear & Real Vehicle History:** The generic damage bar is completely replaced by a simulation of vehicle systems and dozens of individual components — from cylinder-piston groups, turbochargers, injectors, and oil pumps to clutches, CVTs, hydraulic pumps, brakes, bearings, and working units. Every component tracks its own remaining life, accumulated stress from real operating conditions, and individual repair and replacement history, directly affecting the machine's market appraisal (including integration with *Used Equipment Yards*).
- **Simulation of Technical Fluids, Filters, Clogging, and Lubrication:** Simulates the degradation and contamination of technical fluids (engine oil, transmission and hydraulic oils, coolant) and filters based on operating hours, consumable quality, load, temperatures, and system condition. Also simulates radiator, air intake, and air filter clogging driven by environmental conditions, as well as grease consumption on moving joints.
- **Dynamic Multi-Stage Breakdowns:** Dozens of failures with their own trigger conditions, progression, and consequences — from early audible and visual cues (smoke, unusual noises, fluid leaks, dashboard warning lamps) to power loss, overheating, system failures, or complete immobilization.
- **Advanced Thermal, Hydraulic, and Electrical Simulation:**
  - *Thermal dynamics:* engine warm-up and overheating (accounting for design differences and protection systems), along with transmission and hydraulic thermal models.
  - *Hydraulics:* pump delivery, pressure, the impact of oil temperature and condition on hitch, loader, and hydraulic motor performance, and load limits.
  - *Electrical system:* battery modeling (capacity, temperature, wear, and cranking capability), alternator output, voltage sag, jump-starting, and charging.
- **Complete Workshop Ecosystem:**
  - *Dealer workshop* with factory and component warranties, seasonal queues, and express service.
  - *Own farm workshop* with staff hiring and training, equipment upgrades, service bays, and consumable and spare-parts storage.
  - *Mobile workshop*, paid vehicle evacuation, selectable part quality (`Used`, `Aftermarket`, `OEM`, `Premium`), and inspection depth (up to full defectoscopy).
- **Interactive Manual Maintenance & Field Repairs:** Maintain, diagnose, and repair machines yourself using physical tools and equipment — pre-shift inspection, impact wrench, ratchet, filter pliers, grease gun, air compressor, drain pans and carts, jacks, a portable field service station, toolboxes, and an inventory menu with a minimap.
- **Vehicle-Specific Profiles:** Characteristics vary by brand, design, and production year — *Reliability*, *Maintainability*, system layout, component roster, and dashboard instrumentation.
- **Multiplayer & Flexible Configuration:** Full multiplayer support (including dedicated servers and farm-to-farm service partners), built-in tutorial hints, and extensive settings for balance, simplified servicing, and performance.

*…More details on every mechanic can be found in the guide below.*

# Screenshots

<img width="2547" height="1391" alt="x1" src="https://github.com/user-attachments/assets/f58d5dbc-5650-4b1e-8af1-0bf2e01bcddc" />
<img width="3840" height="2160" alt="20261111220937_1" src="https://github.com/user-attachments/assets/a391295b-6cc1-444f-83e7-693c59e0de15" />
<img width="2085" height="1395" alt="Снимок экрана 2026-11-26 213007" src="https://github.com/user-attachments/assets/9595f20f-077f-42f3-9ae2-c8ef1d1a129e" />
<img width="1004" height="664" alt="x4" src="https://github.com/user-attachments/assets/3edcbc27-210d-4a76-a344-1b3ea07dd8c6" />
<img width="3840" height="2160" alt="fsScreen_2026_11_20_16_23_08 (1)" src="https://github.com/user-attachments/assets/2f833f66-a39b-4ee7-9ef8-3a8791d20431" />




# Mod Guide

> [!IMPORTANT]
> The mod is under active development: mechanics and balance are continually expanded and refined, so some details in this guide may be updated over time.

This guide explains how the core systems of ADS work — from individual component wear and the causes of breakdowns to diagnostics, workshops, and hands-on maintenance.

## 1. Core Mechanics: Components, Resource, Stress, and Diagnostics

### Systems and Components

Instead of a single generic damage bar, every vehicle in ADS is modeled as a set of interconnected systems (engine, transmission, hydraulics, cooling, fuel, electrical, chassis, and working units) containing dozens of **individual components**.

The exact component roster varies by machine and follows its real design and category. For example, tracked vehicles use track tensioners instead of front-axle steering linkages, CVT machines have variator assemblies instead of a dry clutch and synchronizers, and harvesters include dedicated harvesting and unloading mechanisms. Each component wears, accumulates load, fails, and is repaired or replaced independently while keeping its own operating history.

### Resource

Shows the remaining service life of a specific component.

- **How it decreases:** Resource gradually declines as a component operates — and for certain components, even while parked if the vehicle is stored outdoors. Harsh operating conditions and poor or overdue consumables noticeably accelerate wear.
- **What it affects:** Resource defines a component's durability margin. The lower it drops, the less accumulated load the part can withstand before failing, and the faster any active breakdown progresses.
- **Repair vs. replacement:** Repair fixes a breakdown and relieves part of the accumulated load (and skilled work may slightly restore remaining life), but it never makes an old part new. Once wear becomes severe, the component crosses the repairability threshold and must be replaced.

### Accumulated Load / Stress

Reflects the cumulative toll of overloads, overheating, neglected maintenance, and operating mistakes.

- **How it builds up:** Under careful operation within normal limits and with properly maintained consumables, stress does not accumulate. Overloads, overheating, poor consumables, and other operating mistakes cause it to build up over time, and it does not go away on its own.
- **What it affects:** Failure risk depends on the relationship between accumulated load and the component's remaining resource. Once stress reaches the available durability margin, a breakdown occurs. Accumulated load can be reduced through timely repair, and replacing the component with a new part resets it completely.

### Efficiency and Hidden Defects

- **Efficiency** reflects a component's current working output. It gradually declines as resource wears down and drops noticeably during active faults, directly affecting machine behavior — reduced power, slower hydraulics, weaker cooling, and other operational symptoms.
- **Hidden defects:** An installed part (especially used or budget aftermarket parts) can have a manufacturing defect. A defective component wears out much faster than normal and fails more readily, yet remains invisible to superficial checks — only a full defectoscopy can reveal it.

### Vehicle Profile: Reliability and Maintainability

Every vehicle receives a construction profile derived from its brand, type, configuration, and production year (administrators can also adjust per-model values directly in game if needed).

- **Reliability** reflects the machine's inherent build quality: all else being equal, a more reliable vehicle consumes resource more slowly and resists harsh operating conditions better. This is a permanent property of the model — it does not drop with wear or rise after repairs, and even high reliability never removes the need for regular maintenance.
- **Maintainability** reflects mechanical complexity and ease of servicing: simpler machines are typically faster and cheaper to service and repair than complex modern equipment packed with electronics and hydraulics.

### Confirmed Data and Diagnostics

ADS is built around observation and diagnostics: exact internal component values are not exposed live. Workshop screens and fleet menus display **data from the last confirmed inspection** and completed work rather than live component state.

- As the vehicle continues working after an inspection, those records gradually become outdated and are flagged accordingly — real wear keeps progressing in the meantime, and new faults may go undetected until the next check.
- The vehicle's overall condition summary reflects remaining component life based on confirmed data, but a high overall score does not rule out a problem in an individual component. Consumables are assessed separately.
- Precision depends on inspection depth: **Visual Inspection** detects active faults and checks consumables without measuring component wear, **Standard Inspection** adds an approximate assessment of component life and efficiency through statuses and color bars, and **Full Defectoscopy** reveals exact resource, efficiency, and load figures as well as hidden breakdowns and defective parts.

## 2. Operating Conditions and Wear Factors

In ADS, components do not wear out simply on an hour meter — resource loss and stress buildup are directly driven by **operating factors**. Some act continuously while harsh conditions persist (overload, overheating, running on degraded oil), while others occur as discrete shocks (such as abrupt PTO engagement under load).

**General rule:** Disengaged and idle assemblies (such as a raised and inactive hitch, disengaged PTO, or turned-off harvesting unit) do not take active work wear, while storing machinery outdoors causes slow passive wear on certain exposed components. Neglected consumables further accelerate wear across related components.

### Engine and Fuel System

- Sustained operation at peak load, running a cold engine under load before warm-up, and overheating.
- Restricted airflow from a clogged air intake or air filter.
- Low or degraded engine oil, as well as deposit buildup from prolonged idling.
- Operating with a nearly empty fuel tank, heavy load on cold fuel, high fuel demand under load, and a clogged fuel filter.

### Transmission and PTO

- Pulling overload, towing trailers with insufficient power reserve, lugging (high load at low RPM), and heavy wheel slip.
- Driving on a cold transmission, transmission oil overheating (especially on CVTs), and low or degraded transmission oil.
- For the PTO — sustained heavy PTO load, abrupt engagement shocks, and operating at an excessively sharp driveline angle.

### Hydraulics

- High working pressure when lifting heavy loads, hydraulic shocks, and operating with thick cold oil or overheated hydraulic fluid.
- Low or degraded hydraulic oil (shared UTTO or separate HVLP), pump cavitation, and running the pump dry at critically low fluid levels.
- Insufficient lubrication on hitch and loader boom joints during active work.

### Cooling System

- Sustained operation at maximum cooling demand, engine overheating, thermal shock from pushing a cold engine hard, and low or degraded coolant.

### Electrical System

- Heavy alternator load (active consumers and charging a deeply discharged battery), frequent or prolonged starter cranking, engine bay overheating, and exposure to precipitation outdoors.

### Chassis

- Vibration from driving fast over rough terrain, heavy braking with loaded trailers, aggressive steering while stationary or at low speed on hard surfaces, and insufficient front-axle and steering lubrication.

### Working Units (Harvesters)

- Harvesting wet crops in damp weather and operating harvesting mechanisms without adequate lubrication.

## 3. Consumables, Fluids, Filters, Clogging, and Lubrication

In addition to component resource, ADS separately models all major consumables and external system contamination. Keeping up with them is the most effective way to slow down wear and avoid costly breakdowns.

### Technical Fluids

Depending on the machine's design, ADS tracks **engine oil**, **transmission/hydraulic oil (UTTO)**, separate **hydraulic oil (HVLP)** on vehicles with an independent hydraulic circuit, and **coolant**.

- Each fluid models both **level** and **condition (quality/degradation)**. Quality gradually deteriorates with operating hours, at a pace shaped by the fluid tier, operating loads, temperatures, and the condition of the system itself.
- A dropping level (from natural consumption or leaks) degrades lubrication and cooling, and a critically low hydraulic oil level causes the hydraulics to stop working and rapidly destroys the pump.
- **Overfilling is also harmful:** filling oil above the normal level causes oil foaming, which degrades lubrication and reduces engine, transmission, or hydraulic performance; excess coolant vents out as the engine warms up.

### Filters

ADS tracks **engine oil**, **fuel**, **transmission/hydraulic** (plus a separate **hydraulic** filter where applicable), and **air** filters.

- Filters gradually clog during operation, restricting flow and weakening system protection: clogged oil and hydraulic filters starve lubrication and pump intake, a clogged fuel filter restricts fuel supply under load, and a clogged air filter chokes engine airflow.
- An air filter can be partially cleaned by blowing it out, but permanent clogging still accumulates over time, so periodic replacement remains necessary.

### Radiator and Air Intake Clogging

External clogging of the radiator and air intake is modeled separately from exterior vehicle dirt and responds to actual working conditions — dust, crop and grass debris, mud, ground surface, weather, active field work, and airflow.

- A clogged radiator sharply reduces cooling capacity and leads to overheating, while a clogged air intake restricts airflow and accelerates air filter clogging.
- This buildup is cleared by **blowing it out** (with an air compressor, an onboard blow gun, or a reversible cooling fan) as well as through workshop service.

### Lubrication of Moving Joints

Depending on the vehicle type, lubrication is tracked across separate zones — front axle and steering, hitch, loader boom, and harvesting work units.

- Grease is consumed during active operation of the corresponding assemblies, and also gradually dries out or washes away while parked (faster outdoors and in rain, depending on grease water resistance). Insufficient lubrication accelerates wear and stress buildup whenever those assemblies work.

### Battery and Replacement Counters

- The **battery** is also modeled as a replaceable consumable with its own health state and replacement counter (see Section 5 for the full electrical simulation).
- Core fluids, filters, and the battery each keep an individual **operating-hours counter since last replacement**, making it easy to track maintenance even when servicing equipment yourself.
- The **service interval** remains strictly a convenient reminder for scheduled maintenance — it has no physical effect on wear and does not replace checking actual consumable condition.

## 4. Breakdowns and Early Warning Signs

In ADS, breakdowns are not arbitrary penalties — they are the direct result of individual component condition and how the machine has been operated. Some faults initially cause only a slight drop in efficiency, while others can leave a vehicle completely immobilized in the field.

### How Breakdowns Occur

- Every breakdown belongs to a specific component and occurs either when accumulated load (stress) reaches its remaining resource, or when the component's resource is completely exhausted.
- The failure mode is not purely random: it is shaped by the component itself and the history of operating factors that stressed it most often.
- Unless a component's resource has been completely depleted, a new breakdown begins at an early stage and may remain subtle at first.

### Gradual Progression and Context

- Breakdowns develop **gradually**: as a fault progresses, symptoms intensify and more severe consequences appear — ranging from slight power loss, slip, or increased fuel consumption to overheating, brake loss, failed hydraulics, or complete engine shutdown.
- Progression is context-dependent and advances while the affected assembly is actually operating (for example, a combine's unloading auger fault progresses during unloading, while drivetrain issues progress under movement and load).
- How fast a breakdown degrades depends on the component's remaining resource (a heavily worn part deteriorates noticeably faster), current operating overloads, and the vehicle's reliability.

### Wear Before Failure and Active Breakdowns

- Even before a distinct breakdown triggers, heavily worn components can gradually show signs of fatigue — such as higher oil consumption, exhaust smoke, or steadily declining system output.
- Once active, a breakdown degrades system performance and, if left unaddressed, can create secondary problems through real physical consequences (such as overheating from a cooling fault or fluid loss from an external leak).

### Spotting Problems Early

- **Vehicle behavior and sounds:** loss of power, rough engine running, transmission or PTO slip, hitch or boom drift under load, and unusual noises (knocking, whistling, grinding, or bearing hum).
- **Visual signs:** changes in exhaust color and density, flickering or failed lights, and — for external leaks — **oil or coolant puddles** forming beneath parked machines (stains remain on the ground and can be washed away with a pressure washer).
- **Dashboard instruments:** modern machines trigger warning lamps and display abnormal temperature, pressure, hydraulic flow, or voltage readings.
- **Inspections:** daily pre-shift checks help catch external symptoms and dropping fluid levels early, while a workshop or impact-wrench inspection confirms the fault.

### Why Early Action Pays Off

The earlier a problem is caught, the cheaper, faster, and safer it is to fix — before it reaches a critical state, interrupts fieldwork, or turns a repairable issue into a costly part replacement.

## 5. Physical Systems Simulation: Thermal, Hydraulics, and Electrical

### Thermal Dynamics

- **Engine and cooling:** Engine temperature is driven by workload heat generation, ambient temperature, ram-air cooling while moving, cooling fan airflow (direct, bimetallic, or electronic viscous drive), radiator clogging, and thermostat state.
- **Differences by design and age:** Older machines with mechanical thermostats respond with more inertia, whereas modern vehicles with electronic control adapt more quickly to changing load. Modern machines also feature staged overheat protection (progressive power limiting up to automatic shutdown), while older machines lack soft limiting and risk serious failure under severe overheating.
- **Warm-up:** Cold engines and cold transmissions do not handle heavy loads well — letting equipment warm up before demanding work, especially in cold weather, helps prevent accelerated wear.
- **Transmission and hydraulic oil:** Transmissions (including CVT and Powershift) have their own thermal model driven by drivetrain load, slip, and driving dynamics. Vehicles with a separate work hydraulic circuit (HVLP) model an independent hydraulic oil thermal loop with its own cooler, whereas on machines with a shared circuit (UTTO), hydraulic heat warms the transmission oil.

### Hydraulics

- **Flow and working pressure:** ADS models hydraulic pump delivery, flow, and system pressure based on engine RPM, pump design, and demand from hitches, loader booms, steering, hydraulic motors, and other active hydraulic functions.
- **Effect of oil temperature and condition:** Thick cold oil restricts pump filling and slows hydraulic movement even at high RPM; overheated or degraded oil increases internal leakage; a clogged filter or low fluid level causes starvation and cavitation. At critically low oil levels, hydraulics stop lifting loads altogether, and running a pump dry rapidly destroys it.
- **Lift capacity and relief protection:** When a load exceeds the hydraulic system's capacity, pressure hits the relief valve and lifting stalls; holding a stalled load continuously heats the oil and stresses the system.

### Electrical System: Battery and Alternator

- **Battery:** ADS models battery charge, temperature (affected by ambient weather, engine bay heat, and self-heating under current), internal resistance, and charge acceptance. A cold or worn battery sags harder under load, charges more slowly, and cranks the starter more weakly. Batteries come in size grades matched to the machine's class.
- **Alternator and consumers:** Alternator output depends on engine RPM, alternator health, and active electrical loads. When demand exceeds alternator output, system voltage sags and the battery discharges; when charging headroom is available, the battery recharges gradually.
- **Storage and external power:** For long storage, you can disconnect the battery terminals via the vehicle setup radial menu to prevent parked drain. A weak battery can be jump-started with jumper cables from another vehicle or recharged with a mobile battery charger (including charging a removed battery separately from the vehicle). The mobile charger has its own battery (100 Ah by default, adjustable in the settings); recharge it at an ADS power outlet with the 8 m cord on its side, or use it directly from the mains while plugged in.

## 6. Workshops, Maintenance, and Fleet Economy

In ADS, repairs and maintenance require time, planning, and choosing the right level of service — instant one-click fixes are gone.

### Core Procedures

- **Inspection:** Available in three depths — *Visual* (detects active faults and checks consumables: exact fluid levels plus approximate condition of fluid quality, filters, battery, lubrication, and clogging, without measuring component wear), *Standard* (adds an approximate assessment of component remaining life and efficiency), and *Full Defectoscopy* (reveals exact resource, efficiency, and accumulated load figures along with hidden faults and defective parts). When scheduling an inspection, you can enable **automatic follow-up** to repair detected faults and/or run a maintenance package right after diagnostics finish.
- **Maintenance:** Replaces fluids, filters, and the battery, greases joints, and cleans the radiator and air intake. You can pick preset packages (*Basic*, *Seasonal*, or *Full* service) or individual items, as well as the consumable quality tier.
- **Component Repair and Replacement:** Repair fixes a fault and reduces accumulated load (and skilled work can slightly restore remaining life), but is only available while the part remains above the repairability wear threshold and the failure is not terminal — otherwise the component must be replaced.
- **Parts Quality:** Four tiers are available when replacing components — `Used`, `Aftermarket`, `OEM`, and `Premium`. They differ in price, wear rate, resistance to heavy loads, and the chance of a hidden defect (used parts also arrive with existing wear and carry no warranty).
- **Time and Operating Hours:** Job duration depends on the vehicle's maintainability, workshop staff, and equipment. Workshops follow operating hours — outside working hours, active work orders pause and resume the next day.

### Workshop Types

- **Dealer Workshop:** Offers the full range of services and diagnostics, **factory and component warranties** (covering repair or replacement of failed and defective parts unless maintenance was severely neglected), **seasonal queues**, and an **express service** option.
- **Own Farm Workshop:** Charges no labor markup — the farm pays only for parts and materials. You can develop it by hiring and training staff, buying equipment, expanding service bays, and using its consumables and spare-parts storage.
- **Mobile Workshop:** On-site field service with a call-out fee and mechanic arrival wait (with a surcharge and longer wait outside regular hours). The mobile workshop also offers a **Quick Fix** option to temporarily roll back an active fault's progress so the machine can finish urgent work or reach the yard.
- **Self-Service:** An overview panel for working directly on the vehicle yourself with physical tools (see Section 7).

### Evacuation, Service Log, and Vehicle Appraisal

- **Evacuation:** Immobilized vehicles can be transported to the dealer or your own workshop via the radial menu for a fee (taking in-game time, or instant depending on settings; pending orders can be cancelled for a refund).
- **Service Log:** Keeps a full history of inspections, repairs, replacements, and expenses for each machine, making it easy to track true ownership costs.
- **Market Appraisal and Used Equipment:** A vehicle's value reflects the actual remaining life of every component, consumable state, detected faults, and recovery costs. Used machines receive a realistic operating history when purchased, and on marketplaces such as *Used Equipment Yards* you can inspect listed machines before buying.

## 7. Hands-On Maintenance, Field Diagnostics, and Tools

Almost any routine procedure in ADS can be performed yourself — back at the yard or right in the field using physical tools and service equipment. Hands-on work always remains optional: you can leave the same jobs to a workshop whenever you prefer.

### Pre-Shift Inspection and Basic Care

- Hold `R` near a vehicle or click the inspection marker with empty hands (`Shift+R` hides or shows bare-hand markers).
- Lets you check fluid levels and condition, radiator and air intake clogging, the air filter, battery, lubrication zones, and external signs of faults.
- The air filter and battery can be removed and installed manually directly through their service points on the machine.

### Field Diagnostics, Repair, and Replacement with the Impact Wrench

- Holding the impact wrench opens the field service radial menu: choose the inspection depth (*Visual*, *Standard*, or *Full Defectoscopy* — the latter requires a diagnostic bench in your own workshop), repair mode, or the self-service overview.
- In inspection mode, the impact wrench scans vehicle component zones directly on the machine and checks field filters; results are saved as you go, and completing all zones produces the same readings as a workshop inspection of that depth.
- In repair mode, you can repair a faulty component on the spot or replace it — removing the old part and fitting a matching new (or used) spare brought from storage or ordered directly through the menu.

### Manual Fluid and Filter Changes

- Hands-on draining and refilling uses a **ratchet** (drain plugs), **drain pans** and an **oil drain cart** (plus built-in drain hoses on large harvesters), **canisters**, and **barrels** with dispenser guns; collected waste fluids are transferred into waste drums or handed over at the dealer.
- **Filter pliers** let you manually remove and install engine oil, fuel, and hydraulic filters.
- If you prefer not to handle drain plugs and pliers manually, you can enable **simplified draining and removal** in ADS settings — fluids, filters, and the battery can then be drained or removed with buttons directly from the pre-shift inspection window.

### Blowing Out, Lubrication, and Field Equipment

- An **air compressor** (and a **blow gun** connected to a machine's onboard air outlet) cleans the radiator, air intake, and removed air filters; on vehicles equipped with a **reversible cooling fan**, blow-outs can be triggered from the cab or set to run automatically on an interval.
- The air compressor, the pumps on the standard **FD-200 fluid dispenser** and **OD-65 drain cart**, and the **BS 140** battery charger run from a live outlet. Take the plug from the cord on the housing and connect it within 8 m. The **MC-60** battery charger runs on its own battery and recharges when plugged in. Switch off **Equipment Needs Power** in the ADS settings to use the equipment without plugging in. The MC-60 and battery-equipped FD-200 and OD-65 retain their charge while the setting is off. Removing and refitting a battery on the same cart also preserves its charge and any restart lock.
- The **FD-200 with a built-in battery** pumps away from an outlet. At nominal flow, a full charge pumps about 2–3 drums of engine oil. Lower flow uses more charge per litre. A full recharge at a live outlet takes about 15 in-game hours. After running empty, the pump can restart at 2% charge. Check the dispenser’s info box for the charge level and charging status.
- The **OD-65 with a built-in battery** runs its pump on the battery. The cord only recharges it. A full charge takes about 4 in-game hours at a live outlet and pumps 576 L, about nine full 65 L loads. The cart draws battery power only while its gun is pumping fluid. If the battery runs flat, plug it in and wait for 2% charge before restarting the pump. The cart’s info box shows the charge level. Both versions can collect used fluids, roll and be emptied by a service station’s suction gun while unplugged.
- A **grease gun** services the lubrication points on the front axle, hitch, loader boom, and harvesting units.
- **Jumper cables**, a **mobile battery charger**, and a **battery tester** help check and restore electrical power in the field.
- The **portable field service station** combines tanks for core fluids, fuel, and waste fluids with integrated hoses, compressed air blow-out, charging/jump-starting, and a tool locker in one transportable unit.

### Tool Storage and Inventory Menu

- Hand tools and consumables can be stored in portable **tool cases** and **onboard vehicle toolboxes**.
- The **Inventory** tab in the ADS menu (`P`) displays all your owned tools, equipment, consumables, and spare parts on a minimap — with free resets to the shop for lost items and remote selling for gear you no longer need.

## 8. AI Workers, Multiplayer, Settings, and Compatibility

### AI Workers

- Supports base-game AI workers as well as *Courseplay* and *AutoDrive*.
- **Speed adaptation:** Under overload or overheating, AI workers automatically reduce working speed to protect the machine (reaction sensitivity can be configured in ADS settings).
- **Pre-shift care and refusal to work:** By default (configurable in settings), a hired worker greases points that need lubrication before starting (paid by the farm) and blows out the radiator, air intake, and air filter. If consumables are in critical condition, the worker may refuse to operate the machine until it is serviced.

### Multiplayer and Service Partners

- Full multiplayer and dedicated server support: the server synchronizes component condition, consumables, breakdowns, workshops, tools, and leak stains across all players.
- **Service partners:** Through the ADS menu, a farm can grant or revoke permission for another farm to manually service its vehicles.

### Mod Settings and Fleet Management

- All key parameters can be configured in the ADS tab of the shop menu (`P`): component lifespan, consumables wear rate, factor stress multiplier, service duration and cost, simplified draining and removal, AI worker behavior, evacuation mode, fuel consumption units, and performance settings (simulation update intervals).
- The same menu lets you reinitialize vehicles and rescale service intervals after changing balance settings, exclude individual vehicles from ADS simulation, and (for administrators) adjust a vehicle model's construction profile.

### Compatibility and Integrations

- **Used Equipment Yards:** Appraises used machinery based on actual component and consumable condition, and lets you inspect listed vehicles before purchasing.
- **The Contractor:** Supports service and repair contracts (field breakdowns, repairs, and maintenance) as well as integration with external staff for your own workshop.
- **Courseplay / AutoDrive:** Works alongside automated helpers for overload and overheat protection and pre-shift care.

*This list is not exhaustive and will be expanded over time.*
