# SRL Liquid Flight Vehicle Tank Sizing Model

**Authors:** Hussain Almatruk, Jonathan Forte

**Current model:** Version 3 MATLAB model

This repository contains the MATLAB sizing and analysis model for the SRL
Liquid Flight Vehicle tank stack. Scorpion is the primary configuration:
an eight-inch vehicle with a 400-psia chamber and 650-psia propellant tanks.
The heritage Taipan configuration uses the same main run sequence.

## Purpose

The model estimates propellant loads, tank volumes and geometry, pressurant
requirements, vehicle mass, and first-pass flight performance from a controlled
set of vehicle inputs. It supports early design trades and makes the design
assumptions visible to the team.

Results are engineering estimates that depend on the vehicle inputs, material
assumptions, vendor data, and simplified thermal and flight models.

## Design Philosophy

Keep editable assumptions in `Vehicles/` and equations in `V3_Files/`. Use
units in variable names, explicit unit conversions, and comments explaining
the physical purpose of each calculation.

Scorpion uses engine mass flow, mixture ratio, and CEA performance values to
derive thrust and reference specific impulse. Its burn duration is the longest
feasible point on a search grid, subject to the thermal cap, pressurant pressure,
tank fit, stack length, and minimum liftoff thrust-to-weight ratio. Taipan uses
its prescribed thrust, specific impulse, and burn duration.

## Repository Structure

```text
.
|-- LiquidFlightVehicle.m        # Main script / run order
|-- UI/                          # Optional interactive MATLAB interface
|-- Vehicles/                    # Vehicle-specific inputs
|   |-- Scorpion.m
|   `-- Taipan.m
|-- V3_Files/                    # Calculation, plotting, and output functions
|-- Extra_Function/              # Optional trade studies and numerical checks
|-- Outputs/                     # Generated Excel sheets and figures
|-- Archive/                     # Older entry points, model versions, and templates
`-- 4in_RASAero_CD_data.CSV       # Aerodynamic lookup data
```

## Main Files

| File | Role |
| --- | --- |
| `LiquidFlightVehicle.m` | Selects the vehicle and calls each calculation and output stage. |
| `Vehicles/Scorpion.m`, `Vehicles/Taipan.m` | Hold editable vehicle assumptions and design limits. |
| `V3_Files/getConstants.m` | Defines physical constants and unit conversions. |
| `V3_Files/getInputs.m` | Loads the selected inputs and derives reference engine performance. |
| `V3_Files/solveBurnTime.m` | Tries Scorpion burn durations from the thermal cap downward, sizing and checking each candidate. |
| `V3_Files/calcMassAndSizing.m` | Calculates propellant loads, tank dimensions, pressurant requirements, mass, length, and reference performance. |
| `V3_Files/calcPressurantThermal.m` | Models nitrogen entering the propellant tanks and cooling/depletion of the pressurant bottle. |
| `V3_Files/runFlightSimulation.m` | Integrates a one-dimensional flight using thrust, gravity, atmospheric density, and drag. |
| `V3_Files/displayResults.m`, `plotVehicleStackup.m`, `writeResults.m` | Print results, plot tank geometry and thermal histories, and write the workbook. |

The run sequence is inputs, burn selection, final sizing, flight, and outputs.
Burn selection calls the sizing and thermal calculations for each trial; the
main script then sizes the selected burn once for flight and reporting.

## How To Run

1. Open MATLAB with Aerospace Toolbox available.
2. Open `LiquidFlightVehicle.m` from the repository root.
3. Select the configuration near the top of the script:

   ```matlab
   vehicle_name = 'Scorpion'; % Or 'Taipan'
   ```

4. Edit assumptions in the matching file under `Vehicles/`.
5. Run `LiquidFlightVehicle.m`.
6. Review the command-window results, generated workbook, and plots in `Outputs/`.

The main script resolves paths from its own location. Set `P.writedata` in the
vehicle input file to control workbook writing.

For the VAPOR interface (Volumetric Analysis & Pressurant Output Report), run:

```matlab
addpath('UI');
LiquidFlightVehicleUI;
```

The UI provides expandable input sections, selectable graphs and tanks,
metric/imperial readouts, and case and result exports. It uses the shared
calculations and leaves the script workflow available. See
[UI instructions](UI/README.md) for controls and scope.

## Scorpion Inputs and Layout

Edit the engine, propellant, tank, thermal, and geometry inputs in
`Vehicles/Scorpion.m`. All gas-law pressures are absolute: the propellant tank
setpoints are 650 psia, while the nitrogen cylinder's 4500-psig service pressure
is converted to absolute pressure using the fill-site ambient pressure.

The tanks are ordered LOX at the bottom, Jet-A in the middle, and nitrogen at
the top. The two intertank gaps are included in the stack length, burn-duration
length constraint, and stack plot. Other vehicle sections are defined for
future layout work and are not yet included in calculations or plots.

| Input | Length | Use |
| --- | --- | --- |
| `gap_lox_fuel_m` | 6 in | LOX-to-Jet-A gap; included in tank stack |
| `gap_fuel_pres_m` | 12 in | Jet-A-to-nitrogen gap; included in tank stack |
| `l_engine_m` | 13 in | Engine at the bottom; reserved for future use |
| `gap_engine_lox_m` | 10 in | Engine-bay space below LOX; reserved for future use |
| `l_avionics_bay_m` | 12 in | Above nitrogen; reserved for future use |
| `l_recovery_bay_m` | 6 in | Above avionics; reserved for future use |
| `l_nose_cone_m` | 30 in | Above recovery; reserved for future use |

These values are entered in inches and converted using `C.IN_TO_M`.
`l_non_tank_allowance_m` is a separate length allowance, currently zero, so the
length constraint covers the tanks and their two intertank gaps.

## Engine Performance and Burn Duration

Scorpion uses the supplied CEA operating point at 400 psia and O/F 2.3.
Reference thrust is calculated from mass flow, vacuum effective exhaust
velocity, exit area, and ambient pressure:

```text
ideal_thrust = mass_flow * vacuum_effective_velocity - ambient_pressure * exit_area
sizing_thrust = thrust_efficiency_ratio * ideal_thrust
Isp = sizing_thrust / (mass_flow * standard_gravity)
```

The provisional thrust multiplier is `0.93^2`. Effective exhaust velocity and
Isp carry the same information, differing by standard gravity; physical exit
velocity alone excludes pressure thrust. The flight calculation varies thrust
with ambient pressure while retaining fixed engine mass flow and CEA inputs.

The burn search starts at `t_burn_max_s` (20 s) and steps downward by
`dt_burn_search_s` (0.05 s). Each candidate resizes the tanks and checks geometry,
pressurant pressure throughout the burn, stack length, and liftoff TWR. The
first passing point is the longest feasible burn on that grid. The result
also identifies why the immediately longer candidate failed.

## Generated Outputs

The model generates vehicle-specific files in `Outputs/`:

- `<Vehicle>_Outputs.xlsx`
- `<Vehicle>_Vehicle_Stackup.png`
- `<Vehicle>_Pressurant_Thermal_Analysis.png`

The Scorpion workbook includes an `Engine and Burn Sizing` sheet with engine
assumptions, selected duration, and limiting constraint. Running the model
replaces the corresponding generated files. Numeric workbook sheets and PNGs
work on macOS; embedding pictures through Excel COM requires Windows.

## Development Workflow

1. Pull before starting work.
2. Keep changes focused and edit assumptions in the vehicle input files.
3. Run the affected vehicle configuration and review warnings and outputs.
4. After changing equations or numerical logic, run the optional checks:

   ```matlab
   addpath('Extra_Function');
   runModelChecks;
   ```

5. Review the diff and commit only the intended source and generated files.

The checks cover physical balances, burn constraints, and timestep sensitivity.
They run separately from the main model and do not write workbooks or plots.
Use `Extra_Function/` for studies and helper analyses outside the main run path.

## Assumptions and Model Limits

- The 20-second burn cap is imposed, not predicted from engine temperature.
- Regulator headroom is an editable differential pressure, currently zero.
- Airframe wall thickness and radial clearance are zero placeholders.
- The selected Scott 60-minute cylinder uses provisional 804723-01 assembly
  data: 550 in³ internal volume, 12.7 lb empty with valve, 24.6-in length,
  and 6.9-in outer diameter. Confirm the actual cylinder and valve combination.
- The nitrogen model uses ideal-gas, constant-property assumptions and
  approximate wall/valve thermal properties. It does not resolve regulator
  flow capacity or high-pressure nitrogen nonideality.
- Material allowables, joints, miscellaneous/plumbing mass, and construction
  assumptions require review against the hardware design.
- Four-inch RASAero coefficients are applied to the eight-inch reference area
  as a placeholder. Flight estimates require matching aerodynamic data.
- Changes to chamber pressure, mixture ratio, or nozzle expansion require
  corresponding CEA performance data.

## References

- [Phase 1 reference](https://www.overleaf.com/read/jwzdsjwwgnff#6aaf7d)
- [Scorpion 400 psi engine calculations](https://docs.google.com/document/d/1X1Ep27Vtz4pJnIM1qgoESLY9VJB0ut85Zi6R2LwFUXU/edit)
- [Selected SCBA Sales cylinder](https://www.scbasalesco.com/product/scott-60-min-4500-psi-carbon-fiber-cylinder-reconditioned/)
- [3M Scott cylinder brochure, page 4](https://multimedia.3m.com/mws/media/1575860O/3m-scott-cylinders-brochure.pdf)
- [NASA specific impulse](https://www.grc.nasa.gov/WWW/k-12/airplane/specimp.html)
