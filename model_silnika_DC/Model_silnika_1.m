clc; close all; clear all;
% PARAMETRY SILNIKA POLOLU 37D (12V, 18.75:1)
U_nom = 12.0;          % Napięcie znamionowe [V]
R     = 2.22;          % Rezystancja uzwojenia [Ohm] (U / I_stall)
L     = 0.001;         % Indukcyjność uzwojenia [H] (1 mH)
kt    = 0.01146;       % Stała momentowa [Nm/A]
kw    = 0.01146;       % Stała napięciowa SEMM [V/(rad/s)]
J     = 0.000012;      % Moment bezwładności wirnika [kg*m^2]
gear  = 18.75;         % Przełożenie przekładni Pololu
Mo    = 0.001;         % Tarcie / moment oporowy na wale silnika [Nm]

% model prosty (L = 0)
A_pr = -(kt * kw) / (R * J);
B_pr = [kt / (R * J), -1 / J];
C_pr = [1;-kw / R];     
D_pr = [0, 0; 1 / R,  0];

sys_prosty = ss(A_pr, B_pr, C_pr, D_pr);

% rozszerzony (z L = 1mH)
A_roz = [-R/L,   -kw/L; kt/J,    0  ];
B_roz = [1/L,    0; 0,   -1/J];
C_roz = [0, 1; 1, 0]; 
D_roz = [0, 0; 0, 0];

sys_rozszerzony = ss(A_roz, B_roz, C_roz, D_roz);

% odpowiedz na skok 12V
t = 0:0.00005:0.05; % Czas symulacji: 50 ms (krótki czas do analizy rozruchu)
u_in  = U_nom * ones(size(t));
Mo_in = Mo * ones(size(t));
U_sim = [u_in', Mo_in'];

[y_pr, t_out] = lsim(sys_prosty, U_sim, t);
[y_roz, ~]    = lsim(sys_rozszerzony, U_sim, t);

% Przeliczenie prędkości kątowej wirnika na RPM po przekładni (dla wyjścia)
rpm_pr  = (y_pr(:,1) * 60 / (2*pi)) / gear;
rpm_roz = (y_roz(:,1) * 60 / (2*pi)) / gear;

% wykres
figure('Name', 'Symulacja Silnika Pololu 37D - Walidacja');

subplot(2,1,1);
plot(t_out*1000, rpm_pr, 'r--', 'LineWidth', 1.5); hold on;
plot(t_out*1000, rpm_roz, 'b-', 'LineWidth', 1.5);
grid on;
title('Prędkość obrotowa na wyjściu przekładni [RPM]');
xlabel('Czas [ms]'); ylabel('Obroty [RPM]');
legend('Model Prosty (L = 0)', 'Model Rozszerzony (L = 1mH)');

subplot(2,1,2);
plot(t_out*1000, y_pr(:,2), 'r--', 'LineWidth', 1.5); hold on;
plot(t_out*1000, y_roz(:,2), 'b-', 'LineWidth', 1.5);
grid on;
title('Prąd wirnika i(t) [A]');
xlabel('Czas [ms]'); ylabel('Prąd [A]');
legend('Model Prosty (L = 0)', 'Model Rozszerzony (L = 1mH)');