function angularAcceleration = calculateRotorAcceleration( ...
    turbine, aerodynamicTorque, generatorTorque, rotorSpeed)
%CALCULATEROTORACCELERATION Apply the torque balance of the drivetrain.
%   ANGULARACCELERATION = CALCULATEROTORACCELERATION(TURBINE,
%   AERODYNAMICTORQUE, GENERATORTORQUE, ROTORSPEED) returns domega/dt in
%   rad/s^2 from
%
%     J * domega/dt = Ta - Tg - B*omega
%
%   Every quantity belongs to the low-speed shaft:
%     turbine           - Structure from getTurbineParameters. It supplies
%                         J (kg*m^2) and B (N*m*s/rad).
%     aerodynamicTorque - Ta (N*m), positive when the wind drives the rotor.
%     generatorTorque   - Tg (N*m), positive when it brakes the rotor.
%                         Multiply a torque on the generator shaft by the
%                         gearbox ratio before passing it to this function.
%     rotorSpeed        - omega (rad/s).
%   The last three inputs can be scalars or arrays of the same size.

arguments
    turbine (1,1) struct
    aerodynamicTorque double {mustBeFinite}
    generatorTorque double {mustBeFinite}
    rotorSpeed double {mustBeFinite}
end

netTorque = aerodynamicTorque - generatorTorque - turbine.rotorDamping .* rotorSpeed;
angularAcceleration = netTorque ./ turbine.drivetrainInertia;
end
