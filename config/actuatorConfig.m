function config = actuatorConfig()
%ACTUATORCONFIG Source values for the blade pitch actuator model.
%   CONFIG = ACTUATORCONFIG() returns the values that describe how far, how
%   fast and how promptly the blades can turn. Call
%   getPitchActuatorParameters to check them and convert them to SI units.
%
%   Fields:
%     reference  - Values copied from the NREL report.
%     assumed    - Modelling choices that the report does not prescribe.
%     simulation - Numerical settings and the default starting point.
%
%   NREL report: J. Jonkman, S. Butterfield, W. Musial and G. Scott,
%   "Definition of a 5-MW Reference Wind Turbine for Offshore System
%   Development", NREL/TP-500-38060, 2009. All sources are listed in
%   docs/engineering/pitch_actuator_model.md.

% --- Limits ---
% The angle limits also belong to the turbine, so they are stored only there.
turbineReference = turbineConfig().reference;
reference.minPitchAngleDeg = turbineReference.minPitchAngleDeg; % deg, Table 7-2, p. 27
reference.maxPitchAngleDeg = turbineReference.maxPitchAngleDeg; % deg, Table 7-2, p. 27
reference.maxPitchRateDeg = 8.0;               % deg/s, both directions, Table 7-2, p. 27

% --- Assumptions ---
% The NREL report gives no realistic response time (p. 26). A step response
% measured on a 400 kW turbine fits 0.3 s (Bindner, Riso-R-920, 1999, p. 18).
% Other sources lead to values between 0.20 and 0.45 s. Zero removes the lag.
assumed.timeConstant = 0.3;                    % s

% --- Numerical settings ---
simulation.sampleTime = 0.0125;                % s, time step of NREL's FAST model, p. 29
simulation.initialPitchAngleDeg = 0.0;         % deg, setting up to rated wind speed, p. 26

config.reference = reference;
config.assumed = assumed;
config.simulation = simulation;
end
