function config = disturbanceConfig()
%DISTURBANCECONFIG Basic values of turbulent wind and of the speed sensor.
%   CONFIG = DISTURBANCECONFIG() returns one structure for the turbulence of the
%   wind and one for the sensor that measures the rotor speed. Everything is
%   switched off. experimentConfig switches on what an experiment needs, and a
%   copy of these values can be changed in the same way.
%
%   Fields of turbulence, used by addTurbulence:
%     isEnabled          - Add turbulence to the wind profile.
%     intensity          - Standard deviation of the wind at one point, divided
%                          by the mean wind speed (-).
%     lengthScale        - Typical size of the large eddies (m).
%     isRotorAveraged    - Average the turbulence over the rotor disc. Without
%                          it, the whole rotor feels the wind of one point.
%     coherenceDecrement - How quickly the wind at two points becomes different
%                          with their distance (-).
%     sampleTime         - Time between two values (s).
%     seed               - Selects the sequence of random numbers.
%
%   Fields of sensor, used by createSpeedSensor:
%     noise.isEnabled         - Add random measurement errors.
%     noise.standardDeviation - Typical size of an error (rad/s).
%     noise.sampleTime        - Time until the error changes (s).
%     noise.seed              - Selects the sequence of random numbers.
%     bias.value              - Constant measurement error (rad/s), zero for none.
%     bias.startTime, bias.endTime - The bias is present from the start time and
%                               gone at the end time (s). Inf keeps it.
%     filter.isEnabled        - Smooth the measurement before the controller.
%     filter.timeConstant     - Response time of the filter (s).
%
%   Sources:
%     [1] B. J. Jonkman, "TurbSim User's Guide: Version 1.50",
%         NREL/TP-500-46198, 2009.
%     [2] T. Esbensen and C. Sloth, "Fault Diagnosis and Fault-Tolerant Control
%         of Wind Turbines", Master's thesis, Aalborg University, 2009.
%     [3] The NREL report of turbineConfig, NREL/TP-500-38060, 2009.

% --- Turbulence ---
turbulence.isEnabled = false;
turbulence.intensity = 0.10;            % project choice, see experimentConfig
% IEC 61400-1, 3rd edition, for hub heights above 60 m: 8.10 * 0.7 * 60 m.
turbulence.lengthScale = 340.2;         % m, [1] eq. 22 and 23, pp. 29-30
turbulence.isRotorAveraged = true;
turbulence.coherenceDecrement = 12;     % IEC 61400-1, 3rd edition, [1] eq. 49, p. 38
turbulence.sampleTime = 0.05;           % s, recommended in [1], p. 9
turbulence.seed = 1;

% --- Measurement noise ---
sensor.noise.isEnabled = false;
sensor.noise.standardDeviation = 0.025; % rad/s, speed encoder on the rotor shaft, [2] Table 3.1, p. 23
sensor.noise.sampleTime = actuatorConfig().simulation.sampleTime; % s, a new error in every update
sensor.noise.seed = 1;

% --- Measurement bias ---
sensor.bias.value = 0;                  % rad/s
sensor.bias.startTime = 0;              % s
sensor.bias.endTime = Inf;              % s

% --- Filter ---
sensor.filter.isEnabled = false;
% NREL filters the measured generator speed with a corner frequency of 0.25 Hz.
sensor.filter.timeConstant = 1 / (2 * pi * 0.25); % s, [3] pp. 17-18

config.turbulence = turbulence;
config.sensor = sensor;
end
