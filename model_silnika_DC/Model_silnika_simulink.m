%% Skrypt ładujący parametry silnika DC, uruchamiający Simulink i rysujący wykres
clear; clc; close all;

%% 1. Parametry znamionowe i elektromechaniczne silnika Pololu 37D (12 V, 18.75:1)
U_nom = 12.0;          % Napięcie zasilania (skok) [V]
R     = 2.22;          % Rezystancja uzwojenia twornika [Ohm] (U_nom / I_stall)
L     = 0.001;         % Indukcyjność uzwojenia twornika [H] (1 mH)
kt    = 0.01146;       % Stała momentowa [Nm/A]
kw    = 0.01146;       % Stała napięciowa SEM [V/(rad/s)]
J     = 0.000012;      % Moment bezwładności wirnika [kg*m^2]
gear  = 18.75;         % Przełożenie przekładni zębatej silnika [-]
Mo    = 0.001;         % Moment oporowy i tarcia na wale wirnika [Nm]

t_sym = '3.0';         % Czas symulacji [s] (stan ustalony)

%% 2. Symulacja modelu rozszerzonego (z indukcyjnością L)
mRoz = 'Model_silnika_DC_rozszerzony';
load_system(mRoz);
set_param(mRoz, 'StopTime', t_sym, 'MaxStep', '0.0001', ...
    'SignalLogging', 'on', 'SignalLoggingName', 'logsout');

phRPM_roz   = get_param([mRoz '/Scope'], 'PortHandles');
lineRPM_roz = get_param(phRPM_roz.Inport(1), 'Line');
set_param(lineRPM_roz, 'Name', 'RPM');
set_param(get_param(lineRPM_roz, 'SrcPortHandle'), 'DataLogging', 'on');

phI_roz   = get_param([mRoz '/Scope1'], 'PortHandles');
lineI_roz = get_param(phI_roz.Inport(1), 'Line');
set_param(lineI_roz, 'Name', 'Prad');
set_param(get_param(lineI_roz, 'SrcPortHandle'), 'DataLogging', 'on');

outRoz    = sim(mRoz);
t_rpm_roz = outRoz.logsout.getElement('RPM').Values.Time;
rpm_roz   = outRoz.logsout.getElement('RPM').Values.Data;
t_i_roz   = outRoz.logsout.getElement('Prad').Values.Time;
i_roz     = outRoz.logsout.getElement('Prad').Values.Data;

%% 3. Symulacja modelu prostego (L = 0)
mPr = 'Model_silnika_DC_prosty';
load_system(mPr);
set_param(mPr, 'StopTime', t_sym, 'MaxStep', '0.0001', ...
    'SignalLogging', 'on', 'SignalLoggingName', 'logsout');

phRPM_pr   = get_param([mPr '/Scope'], 'PortHandles');
lineRPM_pr = get_param(phRPM_pr.Inport(1), 'Line');
set_param(lineRPM_pr, 'Name', 'RPM');
set_param(get_param(lineRPM_pr, 'SrcPortHandle'), 'DataLogging', 'on');

phI_pr   = get_param([mPr '/Scope1'], 'PortHandles');
lineI_pr = get_param(phI_pr.Inport(1), 'Line');
set_param(lineI_pr, 'Name', 'Prad');
set_param(get_param(lineI_pr, 'SrcPortHandle'), 'DataLogging', 'on');

outPr    = sim(mPr);
t_rpm_pr = outPr.logsout.getElement('RPM').Values.Time;
rpm_pr   = outPr.logsout.getElement('RPM').Values.Data;
t_i_pr   = outPr.logsout.getElement('Prad').Values.Time;
i_pr     = outPr.logsout.getElement('Prad').Values.Data;

%% 4. Wypisanie wartości końcowych w stanie ustalonym (t = 3.0 s)
fprintf('--- WARTOŚCI KOŃCOWE (t = %s s) ---\n', t_sym);
fprintf('Model rozszerzony (L = 1 mH): n = %.2f obr/min | i = %.4f A\n', rpm_roz(end), i_roz(end));
fprintf('Model prosty      (L = 0):    n = %.2f obr/min | i = %.4f A\n', rpm_pr(end),  i_pr(end));

%% 5. Wykres porównawczy (jasny motyw, białe tło, czarne opisy)
fig = figure('Color', 'w', 'Position', [100, 100, 820, 560]);
try
    theme(fig, 'light');
catch
end

kolorNiebieski = [0.0000, 0.4470, 0.7410];
kolorCzerwony  = [0.8500, 0.3250, 0.0980];

% Górny wykres: prędkość obrotowa
ax1 = subplot(2, 1, 1);
plot(ax1, t_rpm_pr, rpm_pr, '--', 'Color', kolorCzerwony, 'LineWidth', 1.7); hold(ax1, 'on');
plot(ax1, t_rpm_roz, rpm_roz, '-', 'Color', kolorNiebieski, 'LineWidth', 1.7);
grid(ax1, 'on');
xlim(ax1, [0 1.2]);
ylim(ax1, [0 600]);
set(ax1, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'Box', 'on', 'FontSize', 10);
title(ax1, 'Odpowiedź skokowa prędkości obrotowej na wyjściu przekładni (U = 12 V)', 'Color', 'k', 'FontWeight', 'bold');
xlabel(ax1, 'Czas [s]', 'Color', 'k');
ylabel(ax1, 'Prędkość obrotowa [obr/min]', 'Color', 'k');
lgd1 = legend(ax1, 'Model prosty (L = 0)', 'Model rozszerzony (L = 1 mH)', 'Location', 'southeast');
set(lgd1, 'Color', 'w', 'TextColor', 'k', 'EdgeColor', 'k');

% Dolny wykres: prąd twornika
ax2 = subplot(2, 1, 2);
plot(ax2, t_i_pr * 1000, i_pr, '--', 'Color', kolorCzerwony, 'LineWidth', 1.7); hold(ax2, 'on');
plot(ax2, t_i_roz * 1000, i_roz, '-', 'Color', kolorNiebieski, 'LineWidth', 1.7);
grid(ax2, 'on');
xlim(ax2, [0 15]);
ylim(ax2, [0 6]);
set(ax2, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'Box', 'on', 'FontSize', 10);
title(ax2, 'Przebieg prądu twornika w początkowej fazie rozruchu (0–15 ms)', 'Color', 'k', 'FontWeight', 'bold');
xlabel(ax2, 'Czas [ms]', 'Color', 'k');
ylabel(ax2, 'Prąd twornika [A]', 'Color', 'k');
lgd2 = legend(ax2, 'Model prosty (L = 0)', 'Model rozszerzony (L = 1 mH)', 'Location', 'northeast');
set(lgd2, 'Color', 'w', 'TextColor', 'k', 'EdgeColor', 'k');

exportgraphics(fig, 'porownanie_modeli_dc.png', 'Resolution', 300);