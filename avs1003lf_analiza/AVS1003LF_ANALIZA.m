%% ========================================================================
%  ANALIZA DRGAŃ ZESPOŁU NAPĘDOWEGO (CZUJNIK AVS1003LF, P100)
%  Skrypt pod pracę inżynierską / sprawozdanie:
%  - Krok 1: Audyt danych i porównanie L0–L6 we wszystkich 3 osiach (X, Y, Z)
%  - Kroki 2–8: Szczegółowa diagnostyka L0 (bieg jałowy) vs L6 (maks. obciążenie) w Osi Z

%% KROK 1: JAKOŚĆ DANYCH, PORÓWNANIE L0–L6 W 3 OSIACH ORAZ WYBÓR OSI Z
clear; clc; close all;

folderDanych = 'POMIARY';
loads = {'L0', 'L1', 'L2', 'L3', 'L4', 'L5', 'L6'};
numFiles = length(loads);

dane = struct();
raport = cell(numFiles, 13);

% Konfiguracja parsera CSV (pominięcie 4 linii nagłówka, separator ';')
opts = delimitedTextImportOptions('NumVariables', 4);
opts.DataLines = [5, Inf];
opts.Delimiter = ';';
opts.VariableNames = {'Timestamp', 'AccX', 'AccY', 'AccZ'};
opts.VariableTypes = {'string', 'double', 'double', 'double'};

for k = 1:numFiles
    stan = loads{k};
    nazwaPliku = fullfile(folderDanych, sprintf('Measurement_RAW_P100_%s.csv', stan));
    
    if ~isfile(nazwaPliku)
        error('Nie znaleziono pliku: %s. Ustaw katalog ze skryptem jako Current Folder w MATLAB.', nazwaPliku);
    end
    
    % Odczyt częstotliwości próbkowania fs z nagłówka pliku
    fid = fopen(nazwaPliku, 'r');
    fgetl(fid);
    linia2 = fgetl(fid);
    fclose(fid);
    fs = sscanf(linia2, 'Sampling frequency [Hz]: %f');
    
    % Wczytanie próbek przyspieszeń [g]
    tbl = readtable(nazwaPliku, opts);
    N = height(tbl);
    t = (0:N-1)' / fs;
    
    rawX = tbl.AccX;
    rawY = tbl.AccY;
    rawZ = tbl.AccZ;
    
    % Kontrola jakości danych (Oś Z)
    liczbaNaN    = sum(isnan([rawX; rawY; rawZ]));
    offsetZ      = mean(rawZ);
    p_drift      = polyfit(t, rawZ, 1);
    dryftZ       = p_drift(1);
    maxRunZ      = max(diff([0; find(diff(rawZ) ~= 0); N]));
    maxSkokSigma = max(abs(diff(rawZ))) / std(rawZ);
    
    % Preprocessing: usunięcie składowej stałej i trendu liniowego (detrend)
    procX = detrend(rawX, 'linear');
    procY = detrend(rawY, 'linear');
    procZ = detrend(rawZ, 'linear');
    
    dane.(stan).fs   = fs;
    dane.(stan).N    = N;
    dane.(stan).t    = t;
    dane.(stan).raw  = [rawX, rawY, rawZ];
    dane.(stan).proc = [procX, procY, procZ]; % Kolumny: 1=X, 2=Y, 3=Z
    
    raport(k, :) = {stan, N, round(N/fs, 3), fs, liczbaNaN, ...
                    round(rms(procX), 4), round(rms(procY), 4), round(rms(procZ), 4), ...
                    offsetZ, dryftZ, maxRunZ, round(maxSkokSigma, 2), ...
                    round(max(abs(procZ)), 4)};
end

tabelaJakosci = cell2table(raport, 'VariableNames', ...
    {'Stan', 'Probki_N', 'Czas_s', 'fs_Hz', 'Braki_NaN', ...
     'RMS_X_g', 'RMS_Y_g', 'RMS_Z_g', 'OffsetZ_g', 'DryftZ_g_s', ...
     'MaxPowtorzen_Clip', 'MaxSkok_Sigma', 'PeakZ_g'});
disp('=== RAPORT JAKOŚCI DANYCH I POZIOMÓW RMS W 3 OSIACH (KROK 1 - L0–L6) ===');
disp(tabelaJakosci);

% Wykres 1.1: Porównanie WSZYSTKICH 7 obciążeń (L0–L6) na KAŻDEJ z 3 osi (siatka 7x3)
figure('Name', 'Krok 1.1 - Przebiegi czasowe dla wszystkich obciążeń L0-L6 na każdej osi (X, Y, Z)', ...
       'Position', [50, 40, 1360, 920]);
osieNazwy  = {'Oś X', 'Oś Y', 'Oś Z'};
koloryOsi  = {[0.2 0.85 1.0], [1.0 0.85 0.1], [1.0 0.45 0.2]};
rmsAll     = zeros(numFiles, 3);

for k = 1:numFiles
    stan = loads{k};
    rmsAll(k, :) = rms(dane.(stan).proc);
    
    for ax = 1:3
        subplot(numFiles, 3, (k-1)*3 + ax);
        plot(dane.(stan).t, dane.(stan).proc(:, ax), 'Color', koloryOsi{ax}, 'LineWidth', 0.5);
        grid on;
        ylim([-1 1]);
        
        if k == 1
            title(sprintf('%s | %s (%d żar.)', osieNazwy{ax}, stan, k-1));
        else
            title(sprintf('%s (%d żar.) - %s', stan, k-1, osieNazwy{ax}));
        end
        if ax == 1
            ylabel('Acc [g]');
        end
        if k == numFiles
            xlabel('Czas [s]');
        end
    end
end
sgtitle('Zestawienie przebiegów czasowych przyspieszeń dla wszystkich obciążeń (L0–L6) w osiach X, Y, Z');

% Wykres 1.2: Zbiorcze RMS dla 3 osi (L0–L6) + kontrola przesterowania (L0 vs L6, Oś Z)
figure('Name', 'Krok 1.2 - Wybór osi pomiarowej Z oraz kontrola przesterowania', 'Position', [100, 120, 1260, 480]);

subplot(1, 2, 1);
b_axes = bar(0:6, rmsAll);
b_axes(1).FaceColor = [0.2 0.85 1.0];
b_axes(2).FaceColor = [1.0 0.85 0.1];
b_axes(3).FaceColor = [1.0 0.45 0.2];
grid on;
xticks(0:6);
xticklabels({'L0 (0)', 'L1 (1)', 'L2 (2)', 'L3 (3)', 'L4 (4)', 'L5 (5)', 'L6 (6)'});
title('1) Porównanie wartości skutecznej RMS w osiach X, Y, Z dla L0–L6');
xlabel('Stan obciążenia (liczba załączonych żarówek)');
ylabel('Przyspieszenie RMS [g]');
legend({'Oś X', 'Oś Y', 'Oś Z (wybrana oś główna)'}, 'Location', 'northwest');

subplot(1, 2, 2);
histogram(dane.L0.proc(:, 3), 60, 'Normalization', 'pdf', 'FaceColor', [0.2 0.85 1.0], ...
          'FaceAlpha', 0.55, 'DisplayName', 'L0 (bieg jałowy)'); hold on;
histogram(dane.L6.proc(:, 3), 60, 'Normalization', 'pdf', 'FaceColor', [1.0 0.45 0.2], ...
          'FaceAlpha', 0.55, 'DisplayName', 'L6 (pełne obciążenie)');
grid on;
title('2) Rozkład gęstości amplitud PDF (kontrola braku przesterowania - Oś Z)');
xlabel('Przyspieszenie Z [g]');
ylabel('Gęstość prawdopodobieństwa');
legend('show', 'Location', 'northeast');

save('dane_po_preprocessingu_P100.mat', 'dane', 'tabelaJakosci');



%% KROK 2: ANALIZA WIDMOWA FFT W PAŚMIE CZUJNIKA 0–1000 Hz (OŚ Z: L0 vs L6)
if ~exist('dane', 'var')
    load('dane_po_preprocessingu_P100.mat', 'dane');
end

fs = dane.L0.fs;
z0 = dane.L0.proc(:, 3);  t0 = dane.L0.t;  N0 = length(z0);
z6 = dane.L6.proc(:, 3);  t6 = dane.L6.t;  N6 = length(z6);

% Jednostronne widmo amplitudowe FFT z oknem Hanna (korekcja wzmocnienia koherentnego)
f0 = (0:floor(N0/2))' * (fs / N0);
mag0 = abs(fft(z0 .* hann(N0))) / sum(hann(N0)) * 2;
mag0 = mag0(1:length(f0)); mag0(1) = mag0(1) / 2;

f6 = (0:floor(N6/2))' * (fs / N6);
mag6 = abs(fft(z6 .* hann(N6))) / sum(hann(N6)) * 2;
mag6 = mag6(1:length(f6)); mag6(1) = mag6(1) / 2;

% Identyfikacja częstotliwości obrotowej wirnika (140–175 Hz) i dominanty (10–1000 Hz)
idx_r0 = find(f0 >= 140 & f0 <= 175);
[a_rot0, p_r0] = max(mag0(idx_r0)); f_rot0 = f0(idx_r0(p_r0));

idx_r6 = find(f6 >= 140 & f6 <= 175);
[a_rot6, p_r6] = max(mag6(idx_r6)); f_rot6 = f6(idx_r6(p_r6));

idx_1k6 = find(f6 >= 10 & f6 <= 1000);
[a_dom6, p_d6] = max(mag6(idx_1k6)); f_dom6 = f6(idx_1k6(p_d6));

% Wykres 2.1: Przebiegi czasowe (200 ms) oraz widmo amplitudowe FFT (0–1000 Hz)
figure('Name', 'Krok 2.1 - Analiza widmowa FFT 0-1000 Hz (Oś Z: L0 vs L6)', 'Position', [80, 80, 1280, 650]);

subplot(2, 2, 1);
plot(t0(1:800)*1000, z0(1:800), 'Color', [0.2 0.85 1.0]);
grid on; ylim([-0.9 0.9]);
title('1A) Przebieg czasowy (200 ms) - L0 (bieg jałowy, Oś Z)');
xlabel('Czas [ms]'); ylabel('Przyspieszenie Z [g]');

subplot(2, 2, 2);
plot(t6(1:800)*1000, z6(1:800), 'Color', [1.0 0.45 0.2]);
grid on; ylim([-0.9 0.9]);
title('1B) Przebieg czasowy (200 ms) - L6 (6 żarówek, Oś Z)');
xlabel('Czas [ms]'); ylabel('Przyspieszenie Z [g]');

subplot(2, 1, 2);
plot(f0, mag0, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.1, 'DisplayName', 'L0 (bieg jałowy)'); hold on;
plot(f6, mag6, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.1, 'DisplayName', 'L6 (pełne obciążenie)');
plot(f_rot0, a_rot0, 'o', 'Color', [0.2 0.95 0.55], 'MarkerSize', 7, 'LineWidth', 1.6, ...
     'DisplayName', sprintf('Wirnik 1X (L0): %.2f Hz (%.4f g)', f_rot0, a_rot0));
plot(f_rot6, a_rot6, 'd', 'Color', [0.85 0.55 1.0], 'MarkerSize', 7, 'LineWidth', 1.6, ...
     'DisplayName', sprintf('Wirnik 1X (L6): %.2f Hz (%.4f g)', f_rot6, a_rot6));
plot(f_dom6, a_dom6, 's', 'Color', [1.0 0.85 0.1], 'MarkerSize', 7, 'LineWidth', 1.6, ...
     'DisplayName', sprintf('Zazębienie (L6): %.2f Hz (%.4f g)', f_dom6, a_dom6));
grid on; xlim([0 1000]); ylim([0 0.07]);
title('2) Jednostronne widmo amplitudowe FFT w paśmie czujnika 0–1000 Hz (Okno Hanna, \Deltaf \approx 0.101 Hz)');
xlabel('Częstotliwość [Hz]'); ylabel('Amplituda Z [g]');
legend('show', 'Location', 'northeast');

fprintf('=== PODSUMOWANIE ANALIZY WIDMOWEJ (KROK 2 - OŚ Z: L0 vs L6) ===\n');
fprintf('L0 (bieg jałowy):      f_wirnik = %.2f Hz (%.0f RPM) | f_wyj = %.2f Hz | Amp_1X = %.4f g\n', ...
    f_rot0, f_rot0*60, f_rot0/18.75, a_rot0);
fprintf('L6 (pełne obciążenie): f_wirnik = %.2f Hz (%.0f RPM) | f_wyj = %.2f Hz | Amp_1X = %.4f g | Dominanta = %.2f Hz (%.4f g)\n', ...
    f_rot6, f_rot6*60, f_rot6/18.75, a_rot6, f_dom6, a_dom6);




%% KROK 3: CAŁKOWANIE SYGNAŁU (a -> v -> x) I ROLA FILTRACJI 10–1000 Hz (OŚ Z: L0 vs L6)
if ~exist('dane', 'var')
    load('dane_po_preprocessingu_P100.mat', 'dane');
end

fs = dane.L0.fs;
g_to_ms2 = 9.80665;

t0 = dane.L0.t;
a0_raw_ms2 = dane.L0.raw(:, 3)  * g_to_ms2;
a0_det_ms2 = dane.L0.proc(:, 3) * g_to_ms2;

t6 = dane.L6.t;
a6_raw_ms2 = dane.L6.raw(:, 3)  * g_to_ms2;
a6_det_ms2 = dane.L6.proc(:, 3) * g_to_ms2;

% Filtry kaskadowe Butterwortha 4. rzędu (SOS): LP 1000 Hz oraz HP 10 Hz
[z_lp, p_lp, k_lp] = butter(4, 1000 / (fs/2), 'low');
[sos_lp, g_lp]     = zp2sos(z_lp, p_lp, k_lp);

[z_hp, p_hp, k_hp] = butter(4, 10 / (fs/2), 'high');
[sos_hp, g_hp]     = zp2sos(z_hp, p_hp, k_hp);

% A) Całkowanie NAIWNE (bez filtracji górnoprzepustowej 10 Hz)
v0_naive = cumtrapz(t0, a0_raw_ms2) * 1000;      % [mm/s]
x0_naive = cumtrapz(t0, v0_naive / 1000) * 1000; % [mm]

v6_naive = cumtrapz(t6, a6_raw_ms2) * 1000;      % [mm/s]
x6_naive = cumtrapz(t6, v6_naive / 1000) * 1000; % [mm]

% B) Całkowanie POPRAWNE w paśmie normowym 10–1000 Hz (LP 1000 Hz -> cumtrapz -> Post-HPF 10 Hz)
a0_lp   = filtfilt(sos_lp, g_lp, a0_det_ms2);
v0_filt = filtfilt(sos_hp, g_hp, cumtrapz(t0, a0_lp) * 1000);         % [mm/s]
x0_filt = filtfilt(sos_hp, g_hp, cumtrapz(t0, v0_filt / 1000) * 1e6); % [um]

a6_lp   = filtfilt(sos_lp, g_lp, a6_det_ms2);
v6_filt = filtfilt(sos_hp, g_hp, cumtrapz(t6, a6_lp) * 1000);         % [mm/s]
x6_filt = filtfilt(sos_hp, g_hp, cumtrapz(t6, v6_filt / 1000) * 1e6); % [um]

% Wykres 3.1: Całkowanie naiwne vs filtrowane 10–1000 Hz (L6, Oś Z)
figure('Name', 'Krok 3.1 - Całkowanie naiwne vs filtrowane 10-1000 Hz (L6, Oś Z)', 'Position', [90, 80, 1280, 720]);

subplot(3, 2, 1);
plot(t6, a6_raw_ms2, 'Color', [0.2 0.85 1.0]); grid on;
title('1A) Przyspieszenie surowe a(t) - brak filtracji'); ylabel('a [m/s^2]');

subplot(3, 2, 2);
plot(t6, a6_lp, 'Color', [1.0 0.45 0.2]); grid on;
title('1B) Przyspieszenie po filtracji LP 1000 Hz'); ylabel('a [m/s^2]');

subplot(3, 2, 3);
plot(t6, v6_naive, 'Color', [0.2 0.85 1.0]); grid on;
title('2A) Prędkość v(t) - całkowanie NAIWNE (wolne falowanie < 10 Hz)'); ylabel('v [mm/s]');

subplot(3, 2, 4);
plot(t6, v6_filt, 'Color', [1.0 0.45 0.2]); grid on;
title('2B) Prędkość v(t) - po filtracji 10–1000 Hz (stabilna oscylacja)'); ylabel('v [mm/s]');

subplot(3, 2, 5);
plot(t6, x6_naive, 'Color', [1.0 0.85 0.1], 'LineWidth', 1.3); grid on;
title('3A) Przemieszczenie x(t) - NAIWNE (niefizyczny dryft do > 2 mm)');
xlabel('Czas [s]'); ylabel('x [mm]');

subplot(3, 2, 6);
plot(t6, x6_filt, 'Color', [0.2 0.95 0.55]); grid on;
title('3B) Przemieszczenie x(t) - po filtracji 10–1000 Hz (rzeczywiste \mum)');
xlabel('Czas [s]'); ylabel('x [\mum]');

sgtitle('Wpływ składowych niskoczęstotliwościowych na całkowanie a \rightarrow v \rightarrow x (L6, Oś Z)');

% Wykres 3.2: Bezpośrednie porównanie prędkości i przemieszczenia L0 vs L6 (10–1000 Hz, 100 ms)
figure('Name', 'Krok 3.2 - Porównanie prędkości i przemieszczeń L0 vs L6 (10-1000 Hz)', 'Position', [120, 120, 1260, 460]);
idx100ms = 2000:2400; % 100 ms w środku rekordu

subplot(1, 2, 1);
plot(t0(idx100ms)*1000, v0_filt(idx100ms), 'Color', [0.2 0.85 1.0], 'LineWidth', 1.2, 'DisplayName', 'L0 (bieg jałowy)'); hold on;
plot(t6(idx100ms)*1000, v6_filt(idx100ms), 'Color', [1.0 0.45 0.2], 'LineWidth', 1.2, 'DisplayName', 'L6 (pełne obciążenie)');
grid on;
title('1) Prędkość drgań v(t) w paśmie 10–1000 Hz (fragment 100 ms)');
xlabel('Czas [ms]'); ylabel('Prędkość Z [mm/s]');
legend('show', 'Location', 'northeast');

subplot(1, 2, 2);
plot(t0(idx100ms)*1000, x0_filt(idx100ms), 'Color', [0.2 0.85 1.0], 'LineWidth', 1.2, 'DisplayName', 'L0 (bieg jałowy)'); hold on;
plot(t6(idx100ms)*1000, x6_filt(idx100ms), 'Color', [1.0 0.45 0.2], 'LineWidth', 1.2, 'DisplayName', 'L6 (pełne obciążenie)');
grid on;
title('2) Przemieszczenie drgań x(t) w paśmie 10–1000 Hz (fragment 100 ms)');
xlabel('Czas [ms]'); ylabel('Przemieszczenie Z [\mum]');
legend('show', 'Location', 'northeast');

fprintf('=== PODSUMOWANIE CAŁKOWANIA a -> v -> x (KROK 3 - OŚ Z: L0 vs L6) ===\n');
fprintf('L0 | Naiwne: x_max = %.3f mm | 10-1000 Hz: v_RMS = %.4f mm/s, x_RMS = %.2f um\n', max(abs(x0_naive)), rms(v0_filt), rms(x0_filt));
fprintf('L6 | Naiwne: x_max = %.3f mm | 10-1000 Hz: v_RMS = %.4f mm/s, x_RMS = %.2f um\n', max(abs(x6_naive)), rms(v6_filt), rms(x6_filt));



%% KROK 4: WSKAŹNIKI DRGANIOWE W DZIEDZINIE CZASU I STACJONARNOŚĆ (OŚ Z: L0 vs L6)
if ~exist('dane', 'var')
    load('dane_po_preprocessingu_P100.mat', 'dane');
end

fs = dane.L0.fs;
g_to_ms2 = 9.80665;

t0 = dane.L0.t;  z0_g = dane.L0.proc(:, 3);  z0_ms2 = z0_g * g_to_ms2;
t6 = dane.L6.t;  z6_g = dane.L6.proc(:, 3);  z6_ms2 = z6_g * g_to_ms2;

obliczWskazniki = @(s) [rms(s), max(abs(s)), max(s)-min(s), max(abs(s))/rms(s), kurtosis(s)];

wsk_L0_g   = obliczWskazniki(z0_g);
wsk_L6_g   = obliczWskazniki(z6_g);
wsk_L0_ms2 = obliczWskazniki(z0_ms2);
wsk_L6_ms2 = obliczWskazniki(z6_ms2);

stanyOpis = {'L0 (bieg jałowy) [g]'; 'L6 (pełne obciążenie) [g]'; ...
             'L0 (bieg jałowy) [m/s^2]'; 'L6 (pełne obciążenie) [m/s^2]'};
macierzWsk = [wsk_L0_g; wsk_L6_g; wsk_L0_ms2; wsk_L6_ms2];

tabelaWskaznikow = table(stanyOpis, macierzWsk(:,1), macierzWsk(:,2), ...
    macierzWsk(:,3), macierzWsk(:,4), macierzWsk(:,5), ...
    'VariableNames', {'Stan_i_Jednostka', 'RMS', 'Peak', 'Peak_to_Peak', 'Crest_Factor', 'Kurtoza'});
disp('=== WSKAŹNIKI DRGANIOWE W DZIEDZINIE CZASU (KROK 4 - OŚ Z: L0 vs L6) ===');
disp(tabelaWskaznikow);

% Analiza zmienności w oknach 0.5 s (kontrola stacjonarności)
oknoProbek = round(0.5 * fs);

nSeg0 = floor(length(z0_g) / oknoProbek);
t_seg0 = ((1:nSeg0)' - 0.5) * 0.5;
rms_seg0 = zeros(nSeg0, 1);  kurt_seg0 = zeros(nSeg0, 1);
for i = 1:nSeg0
    seg = z0_g((i-1)*oknoProbek + 1 : i*oknoProbek);
    rms_seg0(i)  = rms(seg);
    kurt_seg0(i) = kurtosis(seg);
end

nSeg6 = floor(length(z6_g) / oknoProbek);
t_seg6 = ((1:nSeg6)' - 0.5) * 0.5;
rms_seg6 = zeros(nSeg6, 1);  kurt_seg6 = zeros(nSeg6, 1);
for i = 1:nSeg6
    seg = z6_g((i-1)*oknoProbek + 1 : i*oknoProbek);
    rms_seg6(i)  = rms(seg);
    kurt_seg6(i) = kurtosis(seg);
end

% Wykres 4.1: Wskaźniki globalne oraz zmienność w oknach 0.5 s
figure('Name', 'Krok 4.1 - Wskaźniki czasowe i kontrola stacjonarności (Oś Z: L0 vs L6)', 'Position', [100, 90, 1280, 680]);

subplot(2, 2, 1);
plot(t0, z0_g, 'Color', [0.2 0.85 1.0], 'LineWidth', 0.6, 'DisplayName', 'Sygnał a_Z(t) - L0'); hold on;
yline(wsk_L0_g(1),  '--', 'Color', [1.0 0.85 0.1],  'LineWidth', 1.5, 'DisplayName', sprintf('RMS = %.4f g', wsk_L0_g(1)));
yline(-wsk_L0_g(1), '--', 'Color', [1.0 0.85 0.1],  'LineWidth', 1.5, 'HandleVisibility', 'off');
yline(wsk_L0_g(2),  ':',  'Color', [1.0 0.35 0.65], 'LineWidth', 1.5, 'DisplayName', sprintf('Peak = %.4f g', wsk_L0_g(2)));
yline(-wsk_L0_g(2), ':',  'Color', [1.0 0.35 0.65], 'LineWidth', 1.5, 'HandleVisibility', 'off');
grid on; ylim([-1.05 1.05]);
title(sprintf('1A) L0 (bieg jałowy): CF = %.2f, Kurtoza = %.2f', wsk_L0_g(4), wsk_L0_g(5)));
xlabel('Czas [s]'); ylabel('Przyspieszenie Z [g]');
legend('show', 'Location', 'southeast');

subplot(2, 2, 2);
plot(t6, z6_g, 'Color', [1.0 0.45 0.2], 'LineWidth', 0.6, 'DisplayName', 'Sygnał a_Z(t) - L6'); hold on;
yline(wsk_L6_g(1),  '--', 'Color', [1.0 0.85 0.1],  'LineWidth', 1.5, 'DisplayName', sprintf('RMS = %.4f g', wsk_L6_g(1)));
yline(-wsk_L6_g(1), '--', 'Color', [1.0 0.85 0.1],  'LineWidth', 1.5, 'HandleVisibility', 'off');
yline(wsk_L6_g(2),  ':',  'Color', [0.2 0.95 0.55], 'LineWidth', 1.5, 'DisplayName', sprintf('Peak = %.4f g', wsk_L6_g(2)));
yline(-wsk_L6_g(2), ':',  'Color', [0.2 0.95 0.55], 'LineWidth', 1.5, 'HandleVisibility', 'off');
grid on; ylim([-1.05 1.05]);
title(sprintf('1B) L6 (pełne obciążenie): CF = %.2f, Kurtoza = %.2f', wsk_L6_g(4), wsk_L6_g(5)));
xlabel('Czas [s]'); ylabel('Przyspieszenie Z [g]');
legend('show', 'Location', 'southeast');

subplot(2, 2, 3);
plot(t_seg0, rms_seg0, '-o', 'Color', [0.2 0.85 1.0], 'LineWidth', 1.5, 'MarkerSize', 5, 'DisplayName', 'L0 (okna 0.5 s)'); hold on;
plot(t_seg6, rms_seg6, '-s', 'Color', [1.0 0.45 0.2], 'LineWidth', 1.5, 'MarkerSize', 5, 'DisplayName', 'L6 (okna 0.5 s)');
grid on; ylim([0 0.25]);
title('2A) Chwilowa wartość RMS w segmentach 0.5 s (ocena stacjonarności)');
xlabel('Czas [s]'); ylabel('RMS Z [g]');
legend('show', 'Location', 'east');

subplot(2, 2, 4);
plot(t_seg0, kurt_seg0, '-o', 'Color', [0.2 0.85 1.0], 'LineWidth', 1.5, 'MarkerSize', 5, 'DisplayName', 'L0 (okna 0.5 s)'); hold on;
plot(t_seg6, kurt_seg6, '-s', 'Color', [1.0 0.45 0.2], 'LineWidth', 1.5, 'MarkerSize', 5, 'DisplayName', 'L6 (okna 0.5 s)');
yline(3.0, '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.4, 'DisplayName', 'Rozkład Gaussa (K = 3.0)');
grid on; ylim([2.0 5.5]);
title('2B) Chwilowa kurtoza w segmentach 0.5 s (wykrywanie impulsowości)');
xlabel('Czas [s]'); ylabel('Kurtoza [-]');
legend('show', 'Location', 'northeast');

sgtitle('Analiza wskaźników drgań w dziedzinie czasu (Oś Z: L0 vs L6)');



%% KROK 5: METODYKA WYZNACZANIA VRMS I WRAŻLIWOŚĆ NA ZAKŁÓCENIA LF (OŚ Z: L0 vs L6)
if ~exist('dane', 'var')
    load('dane_po_preprocessingu_P100.mat', 'dane');
end

fs = dane.L0.fs;
g_to_ms2 = 9.80665;

t0 = dane.L0.t;  a0_ms2 = dane.L0.proc(:, 3) * g_to_ms2;
t6 = dane.L6.t;  a6_ms2 = dane.L6.proc(:, 3) * g_to_ms2;

[z_lp, p_lp, k_lp] = butter(4, 1000 / (fs/2), 'low');
[sos_lp, g_lp]     = zp2sos(z_lp, p_lp, k_lp);

[z_hp, p_hp, k_hp] = butter(4, 10 / (fs/2), 'high');
[sos_hp, g_hp]     = zp2sos(z_hp, p_hp, k_hp);

[z_bp, p_bp, k_bp] = butter(4, [10, 1000] / (fs/2), 'bandpass');
[sos_bp, g_bp]     = zp2sos(z_bp, p_bp, k_bp);

% Porównanie metod wyznaczania VRMS
v0_unfilt     = detrend(cumtrapz(t0, a0_ms2) * 1000, 'constant');
v6_unfilt     = detrend(cumtrapz(t6, a6_ms2) * 1000, 'constant');

v0_preBP_full = detrend(cumtrapz(t0, filtfilt(sos_bp, g_bp, a0_ms2)) * 1000, 'constant');
v6_preBP_full = detrend(cumtrapz(t6, filtfilt(sos_bp, g_bp, a6_ms2)) * 1000, 'constant');

trimN = round(0.5 * fs);
v0_preBP_trim = detrend(v0_preBP_full(trimN+1 : end-trimN), 'constant');
v6_preBP_trim = detrend(v6_preBP_full(trimN+1 : end-trimN), 'constant');

a0_lp     = filtfilt(sos_lp, g_lp, a0_ms2);
a6_lp     = filtfilt(sos_lp, g_lp, a6_ms2);
v0_postHP = filtfilt(sos_hp, g_hp, cumtrapz(t0, a0_lp) * 1000);
v6_postHP = filtfilt(sos_hp, g_hp, cumtrapz(t6, a6_lp) * 1000);

vrms0_fd = deal_vrms_fd(a0_ms2, fs, 10, 1000);
vrms6_fd = deal_vrms_fd(a6_ms2, fs, 10, 1000);

metodyOpis = { ...
    '1. Bez filtracji HPF (cumtrapz + detrend)'; ...
    '2A. Pre-BP 10-1000 Hz -> cumtrapz (pełny rekord)'; ...
    '2B. Pre-BP 10-1000 Hz -> cumtrapz (bez 0.5s brzegów)'; ...
    '3. LP 1000 Hz -> cumtrapz -> Post-HPF 10 Hz (zalecana)'; ...
    '4. Całkowanie widmowe FFT (10-1000 Hz, Parseval)'};

tabelaMetod = table(metodyOpis, ...
    [rms(v0_unfilt); rms(v0_preBP_full); rms(v0_preBP_trim); rms(v0_postHP); vrms0_fd], ...
    [rms(v6_unfilt); rms(v6_preBP_full); rms(v6_preBP_trim); rms(v6_postHP); vrms6_fd], ...
    'VariableNames', {'Metoda_Wyznaczania_VRMS', 'L0_VRMS_mm_s', 'L6_VRMS_mm_s'});
disp('=== PORÓWNANIE METOD WYZNACZANIA VRMS (KROK 5 - OŚ Z: L0 vs L6) ===');
disp(tabelaMetod);

% Wrażliwość VRMS na częstotliwość odcięcia fc filtru HPF
fc_sweep = [0.5, 1, 2, 5, 8, 10, 15, 20, 50, 100];
nFc = length(fc_sweep);
vrms0_sweep_time = zeros(1, nFc);  vrms6_sweep_time = zeros(1, nFc);
vrms0_sweep_fd   = zeros(1, nFc);  vrms6_sweep_fd   = zeros(1, nFc);

v0_raw_lp = cumtrapz(t0, a0_lp) * 1000;
v6_raw_lp = cumtrapz(t6, a6_lp) * 1000;

for i = 1:nFc
    fc = fc_sweep(i);
    [zh, ph, kh] = butter(4, fc / (fs/2), 'high');
    [sosh, gh]   = zp2sos(zh, ph, kh);
    
    vrms0_sweep_time(i) = rms(filtfilt(sosh, gh, v0_raw_lp));
    vrms6_sweep_time(i) = rms(filtfilt(sosh, gh, v6_raw_lp));
    vrms0_sweep_fd(i)   = deal_vrms_fd(a0_ms2, fs, fc, 1000);
    vrms6_sweep_fd(i)   = deal_vrms_fd(a6_ms2, fs, fc, 1000);
end

% Test odporności na zakłócenie niskoczęstotliwościowe (0.005 g @ 1.5 Hz + 0.002 g DC)
zaklocenie_ms2 = (0.005 * sin(2 * pi * 1.5 * t6) + 0.002) * g_to_ms2;
a6_zaklocone   = a6_ms2 + zaklocenie_ms2;
v6_zakl_unfilt = detrend(cumtrapz(t6, a6_zaklocone) * 1000, 'constant');
v6_zakl_filt   = filtfilt(sos_hp, g_hp, cumtrapz(t6, filtfilt(sos_lp, g_lp, a6_zaklocone)) * 1000);

% Wykres 5.1: Wrażliwość VRMS na fc oraz odporność na zakłócenia niskoczęstotliwościowe
figure('Name', 'Krok 5.1 - Wrażliwość VRMS na filtrację HPF i zakłócenia LF (Oś Z: L0 vs L6)', 'Position', [90, 80, 1280, 680]);

subplot(2, 2, 1);
semilogx(fc_sweep, vrms0_sweep_time, '-o', 'Color', [0.2 0.85 1.0], 'LineWidth', 1.6, 'MarkerSize', 5, 'DisplayName', 'L0 - Post-HPF (czas)'); hold on;
semilogx(fc_sweep, vrms0_sweep_fd,   '--s', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.3, 'MarkerSize', 4, 'DisplayName', 'L0 - Widmo FFT (Parseval)');
semilogx(fc_sweep, vrms6_sweep_time, '-o', 'Color', [1.0 0.45 0.2], 'LineWidth', 1.6, 'MarkerSize', 5, 'DisplayName', 'L6 - Post-HPF (czas)');
semilogx(fc_sweep, vrms6_sweep_fd,   '--d', 'Color', [1.0 0.85 0.1], 'LineWidth', 1.3, 'MarkerSize', 4, 'DisplayName', 'L6 - Widmo FFT (Parseval)');
xline(10, ':', 'Color', [1.0 0.35 0.65], 'LineWidth', 1.6, 'DisplayName', 'Próg normy ISO: f_c = 10 Hz');
grid on;
title('1) Wrażliwość VRMS na częstotliwość odcięcia f_c filtru HPF');
xlabel('Częstotliwość odcięcia f_c [Hz]'); ylabel('VRMS [mm/s]');
legend('show', 'Location', 'northeast');

subplot(2, 2, 2);
plot(t6, v6_unfilt, 'Color', [1.0 0.85 0.1], 'LineWidth', 1.0, 'DisplayName', sprintf('Bez HPF (VRMS = %.3f mm/s)', rms(v6_unfilt))); hold on;
plot(t6, v6_postHP, 'Color', [0.2 0.85 1.0], 'LineWidth', 0.9, 'DisplayName', sprintf('Filtr 10–1000 Hz (VRMS = %.3f mm/s)', rms(v6_postHP)));
grid on;
title('2) Prędkość v(t) dla L6: eliminacja wolnych dryftów < 10 Hz');
xlabel('Czas [s]'); ylabel('Prędkość Z [mm/s]');
legend('show', 'Location', 'northeast');

subplot(2, 1, 2);
plot(t6, v6_zakl_unfilt, 'Color', [1.0 0.35 0.65], 'LineWidth', 1.4, ...
    'DisplayName', sprintf('Bez filtracji HPF: VRMS = %.1f mm/s (błąd +%.0f%%!)', rms(v6_zakl_unfilt), (rms(v6_zakl_unfilt)/rms(v6_postHP)-1)*100)); hold on;
plot(t6, v6_zakl_filt, 'Color', [0.2 0.95 0.55], 'LineWidth', 1.0, ...
    'DisplayName', sprintf('Filtr 10–1000 Hz: VRMS = %.4f mm/s (odporność na dryft)', rms(v6_zakl_filt)));
grid on;
title('3) Test odporności na zakłócenie niskoczęstotliwościowe 0.005 g (1.5 Hz) + 0.002 g DC (L6)');
xlabel('Czas [s]'); ylabel('Prędkość Z [mm/s]');
legend('show', 'Location', 'northwest');



%% KROK 6: PROJEKT FILTRÓW 10–1000 Hz (IIR vs FIR) ORAZ ISO_VRMS (OŚ Z: L0 vs L6)
if ~exist('dane', 'var')
    load('dane_po_preprocessingu_P100.mat', 'dane');
end

fs = dane.L0.fs;
g_to_ms2 = 9.80665;
f_pasmo = [10, 1000];

% A) Filtr IIR: Butterworth 4. rzędu (SOS)
[z_iir, p_iir, k_iir] = butter(4, f_pasmo / (fs/2), 'bandpass');
[sos_iir, g_iir]        = zp2sos(z_iir, p_iir, k_iir);

[z_lp, p_lp, k_lp] = butter(4, 1000 / (fs/2), 'low');
[sos_lp, g_lp]     = zp2sos(z_lp, p_lp, k_lp);
[z_hp, p_hp, k_hp] = butter(4, 10 / (fs/2), 'high');
[sos_hp, g_hp]     = zp2sos(z_hp, p_hp, k_hp);

% B) Filtr FIR: Faza liniowa, okno Hamminga, rząd M = 1200
M_fir = 1200;
b_fir = fir1(M_fir, f_pasmo / (fs/2), 'bandpass', hamming(M_fir + 1));

% Charakterystyki częstotliwościowe i opóźnienie grupowe
nFreq = 16384;
[H_iir, f_resp] = freqz(sos_iir, nFreq, fs);
H_iir = H_iir * g_iir;
[H_fir, ~]      = freqz(b_fir, 1, nFreq, fs);

mag_iir_dB = 20 * log10(max(abs(H_iir), 1e-12));
mag_fir_dB = 20 * log10(max(abs(H_fir), 1e-12));

[gd_iir_samp, f_gd] = grpdelay(sos_iir, nFreq, fs);
[gd_fir_samp, ~]    = grpdelay(b_fir, 1, nFreq, fs);
gd_iir_ms = (gd_iir_samp / fs) * 1000;
gd_fir_ms = (gd_fir_samp / fs) * 1000;

% Obliczenie VRMS surowego oraz ISO_VRMS (IIR vs FIR) wyłącznie dla L0 i L6
stanySkrajne  = {'L0', 'L6'};
vrms_surowe   = zeros(2, 1);
iso_vrms_iir  = zeros(2, 1);
iso_vrms_fir  = zeros(2, 1);
roznica_proc  = zeros(2, 1);

for k = 1:2
    stan = stanySkrajne{k};
    tk = dane.(stan).t;
    ak_ms2 = dane.(stan).proc(:, 3) * g_to_ms2;
    
    vrms_surowe(k)  = rms(detrend(cumtrapz(tk, ak_ms2) * 1000, 'constant'));
    
    vk_iir = filtfilt(sos_hp, g_hp, cumtrapz(tk, filtfilt(sos_lp, g_lp, ak_ms2)) * 1000);
    iso_vrms_iir(k) = rms(vk_iir);
    
    vk_fir = filtfilt(b_fir, 1, cumtrapz(tk, ak_ms2) * 1000);
    iso_vrms_fir(k) = rms(vk_fir);
    
    roznica_proc(k) = abs(iso_vrms_fir(k) - iso_vrms_iir(k)) / iso_vrms_iir(k) * 100;
end

tabelaISO = table({'L0 (bieg jałowy)'; 'L6 (pełne obciążenie)'}, vrms_surowe, iso_vrms_iir, iso_vrms_fir, roznica_proc, ...
    'VariableNames', {'Stan', 'VRMS_Surowe_mm_s', 'ISO_VRMS_IIR_mm_s', 'ISO_VRMS_FIR_mm_s', 'Roznica_IIR_FIR_proc'});
disp('=== PORÓWNANIE FILTRÓW IIR ORAZ FIR DLA ISO_VRMS (KROK 6 - OŚ Z: L0 vs L6) ===');
disp(tabelaISO);

% Wykres 6.1: Charakterystyki filtrów IIR vs FIR
figure('Name', 'Krok 6.1 - Charakterystyki filtrów pasmowoprzepustowych 10-1000 Hz (IIR vs FIR)', 'Position', [90, 80, 1300, 700]);

subplot(2, 2, 1);
plot(f_resp, mag_iir_dB, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.6, 'DisplayName', 'IIR Butterworth (4. rząd)'); hold on;
plot(f_resp, mag_fir_dB, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.6, 'DisplayName', 'FIR Hamming (M = 1200)');
xline(10,   '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.2, 'DisplayName', 'Granice pasma: 10 Hz i 1000 Hz');
xline(1000, '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.2, 'HandleVisibility', 'off');
yline(-3,   ':',  'Color', [1.0 0.85 0.1],  'LineWidth', 1.2, 'DisplayName', 'Próg -3 dB');
grid on; xlim([0 1500]); ylim([-90 5]);
title('1) Charakterystyka amplitudowa |H(f)| w pasmie 0–1500 Hz');
xlabel('Częstotliwość [Hz]'); ylabel('Wzmocnienie [dB]');
legend('show', 'Location', 'southwest');

subplot(2, 2, 2);
plot(f_resp, mag_iir_dB, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.7, 'DisplayName', 'IIR Butterworth (4. rząd)'); hold on;
plot(f_resp, mag_fir_dB, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.7, 'DisplayName', 'FIR Hamming (M = 1200)');
xline(10, '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.3, 'DisplayName', 'f_{c1} = 10 Hz');
yline(-3, ':',  'Color', [1.0 0.85 0.1],  'LineWidth', 1.3, 'DisplayName', 'Próg -3 dB');
grid on; xlim([0 30]); ylim([-60 3]);
title('2) Zbliżenie na dolne zbocze odcięcia (0–30 Hz)');
xlabel('Częstotliwość [Hz]'); ylabel('Wzmocnienie [dB]');
legend('show', 'Location', 'southeast');

subplot(2, 2, 3);
plot(f_gd, gd_iir_ms, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.6, 'DisplayName', 'IIR Butterworth (nieliniowa faza)'); hold on;
plot(f_gd, gd_fir_ms, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.6, 'DisplayName', 'FIR Hamming (stałe opóźnienie 150 ms)');
grid on; xlim([10 1000]); ylim([0 180]);
title('3) Opóźnienie grupowe przy filtracji przyczynowej (filter)');
xlabel('Częstotliwość [Hz]'); ylabel('Opóźnienie grupowe [ms]');
legend('show', 'Location', 'east');

ak6_ms2 = dane.L6.proc(:, 3) * g_to_ms2;
t6      = dane.L6.t;
v6_iir  = filtfilt(sos_hp, g_hp, cumtrapz(t6, filtfilt(sos_lp, g_lp, ak6_ms2)) * 1000);
v6_fir  = filtfilt(b_fir, 1, cumtrapz(t6, ak6_ms2) * 1000);

idxZoom = 2000:2400;
subplot(2, 2, 4);
plot(t6(idxZoom)*1000, v6_iir(idxZoom), 'Color', [0.2 0.85 1.0], 'LineWidth', 1.5, 'DisplayName', 'Prędkość v(t) - IIR (filtfilt)'); hold on;
plot(t6(idxZoom)*1000, v6_fir(idxZoom), '--', 'Color', [1.0 0.85 0.1], 'LineWidth', 1.4, 'DisplayName', 'Prędkość v(t) - FIR (filtfilt)');
grid on;
title('4) Zgodność fazowa i amplitudowa v(t) po filtracji IIR vs FIR (L6, 100 ms)');
xlabel('Czas [ms]'); ylabel('Prędkość Z [mm/s]');
legend('show', 'Location', 'northeast');

% Wykres 6.2: Porównanie VRMS surowego oraz ISO_VRMS (IIR vs FIR) dla L0 i L6
figure('Name', 'Krok 6.2 - Porównanie VRMS surowego i ISO_VRMS (IIR vs FIR) dla L0 i L6', 'Position', [120, 120, 950, 480]);
daneSlupki = [vrms_surowe, iso_vrms_iir, iso_vrms_fir];
b_bar = bar([1, 2], daneSlupki, 0.55);
b_bar(1).FaceColor = [1.0 0.35 0.65];
b_bar(2).FaceColor = [0.2 0.85 1.0];
b_bar(3).FaceColor = [1.0 0.85 0.1];
hold on;
yline(0.71, '-.', 'Color', [0.85 0.55 1.0], 'LineWidth', 1.5, 'DisplayName', 'Granica Strefy A wg ISO 10816-1 Klasa I (0.71 mm/s)');
yline(1.40, '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.6, 'DisplayName', 'Granica Strefy A wg ISO 10816-3 (1.40 mm/s)');
grid on; ylim([0 1.6]);
xticks([1 2]);
xticklabels({'L0 (bieg jałowy)', 'L6 (pełne obciążenie)'});
title('Porównanie VRMS surowego z normowym ISO\_VRMS (IIR vs FIR) dla L0 i L6');
xlabel('Stan obciążenia'); ylabel('Prędkość skuteczna drgań [mm/s]');
legend({'VRMS surowe (bez HPF)', 'ISO\_VRMS (IIR Butterworth)', 'ISO\_VRMS (FIR Hamming)', ...
        'Granica Strefy A wg ISO 10816-1 Klasa I (0.71 mm/s)', 'Granica Strefy A wg ISO 10816-3 (1.40 mm/s)'}, 'Location', 'northwest');



%% KROK 7: ANALIZA CZASOWO-CZĘSTOTLIWOŚCIOWA (STFT) I DEMODULACJA OBWIEDNI (OŚ Z: L0 vs L6)
if ~exist('dane', 'var')
    load('dane_po_preprocessingu_P100.mat', 'dane');
end

fs = dane.L0.fs;
z0 = dane.L0.proc(:, 3);  t0 = dane.L0.t;
z6 = dane.L6.proc(:, 3);  t6 = dane.L6.t;

% 1. Spektrogram STFT (okno 2048 = 512 ms, df = 1.95 Hz)
win_long  = 2048;
over_long = 1792;
nfft_stft = 4096;

[S0, f_stft0, t_stft0] = spectrogram(z0, hann(win_long), over_long, nfft_stft, fs);
[S6, f_stft6, t_stft6] = spectrogram(z6, hann(win_long), over_long, nfft_stft, fs);

mag_S0_dB = 20 * log10(abs(S0) / sum(hann(win_long)) * 2 + 1e-12);
mag_S6_dB = 20 * log10(abs(S6) / sum(hann(win_long)) * 2 + 1e-12);

figure('Name', 'Krok 7.1 - Spektrogram STFT w paśmie 0-1000 Hz (Oś Z: L0 vs L6)');

subplot(1, 2, 1);
imagesc(t_stft0, f_stft0, mag_S0_dB);
axis xy; ylim([0 1000]); clim([-85 -25]);
colormap(turbo);
cb1 = colorbar; cb1.Label.String = 'Amplituda [dB re 1 g]';
title('1) Spektrogram STFT - L0 (bieg jałowy, okno 512 ms)');
xlabel('Czas [s]'); ylabel('Częstotliwość [Hz]');

subplot(1, 2, 2);
imagesc(t_stft6, f_stft6, mag_S6_dB);
axis xy; ylim([0 1000]); clim([-85 -25]);
colormap(turbo);
cb2 = colorbar; cb2.Label.String = 'Amplituda [dB re 1 g]';
title('2) Spektrogram STFT - L6 (pełne obciążenie, okno 512 ms)');
xlabel('Czas [s]'); ylabel('Częstotliwość [Hz]');

sgtitle('Rozkład energii drgań w dziedzinie czasu i częstotliwości (Oś Z, pasmo 0–1000 Hz)');

% 2. Śledzenie chwilowej częstotliwości obrotowej wirnika f_wirnik(t)
mag_S0_lin = abs(S0) / sum(hann(win_long)) * 2;
mag_S6_lin = abs(S6) / sum(hann(win_long)) * 2;

idx_rot0 = find(f_stft0 >= 140 & f_stft0 <= 175);
[amp_ridge0, pos0] = max(mag_S0_lin(idx_rot0, :), [], 1);
f_ridge0 = f_stft0(idx_rot0(pos0));

idx_rot6 = find(f_stft6 >= 140 & f_stft6 <= 175);
[amp_ridge6, pos6] = max(mag_S6_lin(idx_rot6, :), [], 1);
f_ridge6 = f_stft6(idx_rot6(pos6));

% 3. Demodulacja obwiedni (transformata Hilberta w paśmie 400–1000 Hz)
[z_env, p_env, k_env] = butter(4, [400, 1000] / (fs/2), 'bandpass');
[sos_env, g_env]      = zp2sos(z_env, p_env, k_env);

z0_hf = filtfilt(sos_env, g_env, z0);
z6_hf = filtfilt(sos_env, g_env, z6);

env0 = abs(hilbert(z0_hf));
env6 = abs(hilbert(z6_hf));

env0_ac = detrend(env0, 'constant');
env6_ac = detrend(env6, 'constant');

N0 = length(env0_ac);
f_env0 = (0:floor(N0/2))' * (fs / N0);
mag_env0 = abs(fft(env0_ac .* hann(N0))) / sum(hann(N0)) * 2;
mag_env0 = mag_env0(1:length(f_env0));

N6 = length(env6_ac);
f_env6 = (0:floor(N6/2))' * (fs / N6);
mag_env6 = abs(fft(env6_ac .* hann(N6))) / sum(hann(N6)) * 2;
mag_env6 = mag_env6(1:length(f_env6));

figure('Name', 'Krok 7.2 - Śledzenie f_wirnik(t) oraz Analiza Obwiedni Hilberta (Oś Z)', 'Position', [130, 90, 1300, 680]);

subplot(2, 2, 1);
plot(t_stft0, f_ridge0, '-o', 'Color', [0.2 0.85 1.0], 'LineWidth', 1.5, 'MarkerSize', 3, ...
    'DisplayName', sprintf('L0 (śr. %.2f Hz, \\sigma = %.2f Hz)', mean(f_ridge0), std(f_ridge0))); hold on;
plot(t_stft6, f_ridge6, '-s', 'Color', [1.0 0.45 0.2], 'LineWidth', 1.5, 'MarkerSize', 3, ...
    'DisplayName', sprintf('L6 (śr. %.2f Hz, \\sigma = %.2f Hz)', mean(f_ridge6), std(f_ridge6)));
grid on; ylim([142 170]);
title('1) Śledzenie częstotliwości obrotowej wirnika f_{wirnik}(t)');
xlabel('Czas [s]'); ylabel('Częstotliwość [Hz]');
legend('show', 'Location', 'east');

subplot(2, 2, 2);
plot(t_stft0, amp_ridge0, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.5, 'DisplayName', 'L0 (bieg jałowy)'); hold on;
plot(t_stft6, amp_ridge6, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.5, 'DisplayName', 'L6 (pełne obciążenie)');
grid on;
title('2) Chwilowa amplituda składowej obrotowej A_{wirnik}(t)');
xlabel('Czas [s]'); ylabel('Amplituda Z [g]');
legend('show', 'Location', 'northeast');

idxZoom = 4000:5000;
subplot(2, 2, 3);
plot(t6(idxZoom)*1000, z6_hf(idxZoom), 'Color', [0.2 0.85 1.0], 'LineWidth', 0.8, 'DisplayName', 'Sygnał pasmowy 400–1000 Hz'); hold on;
plot(t6(idxZoom)*1000, env6(idxZoom), 'Color', [1.0 0.85 0.1], 'LineWidth', 1.8, 'DisplayName', 'Obwiednia Hilberta |x_a(t)|');
grid on;
title('3) Demodulacja obwiedni (L6, 250 ms, pasmo 400–1000 Hz)');
xlabel('Czas [ms]'); ylabel('Przyspieszenie Z [g]');
legend('show', 'Location', 'northeast');

subplot(2, 2, 4);
plot(f_env0, mag_env0, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.2, 'DisplayName', 'Widmo obwiedni - L0'); hold on;
plot(f_env6, mag_env6, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.3, 'DisplayName', 'Widmo obwiedni - L6');
xline(7.98,  '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.2, 'DisplayName', '1x f_{wyj} = 7.98 Hz (wał wyjściowy)');
xline(15.95, ':',  'Color', [1.0 0.85 0.1],  'LineWidth', 1.2, 'DisplayName', '2x i 3x f_{wyj} (15.95 Hz, 24.03 Hz)');
xline(24.03, ':',  'Color', [1.0 0.85 0.1],  'LineWidth', 1.2, 'HandleVisibility', 'off');
grid on; xlim([1 140]);
title('4) Widmo obwiedni (1–140 Hz): wykrycie harmonicznych wału wyjściowego');
xlabel('Częstotliwość modulująca [Hz]'); ylabel('Amplituda obwiedni [g]');
legend('show', 'Location', 'northeast');

sgtitle('Diagnostyka czasowo-częstotliwościowa i demodulacja obwiedni (Oś Z: L0 vs L6)');



%% KROK 8: ZBIORCZA SYNTEZA DIAGNOSTYCZNA (OŚ Z: L0 vs L6, PASMO 0–1000 Hz)
if ~exist('dane', 'var')
    load('dane_po_preprocessingu_P100.mat', 'dane');
end

fs = dane.L0.fs;
g_to_ms2 = 9.80665;

t0 = dane.L0.t;  z0_g = dane.L0.proc(:, 3);  z0_ms2 = z0_g * g_to_ms2;  N0 = length(z0_g);
t6 = dane.L6.t;  z6_g = dane.L6.proc(:, 3);  z6_ms2 = z6_g * g_to_ms2;  N6 = length(z6_g);

[z_lp, p_lp, k_lp] = butter(4, 1000 / (fs/2), 'low');
[sos_lp, g_lp]     = zp2sos(z_lp, p_lp, k_lp);
[z_hp, p_hp, k_hp] = butter(4, 10 / (fs/2), 'high');
[sos_hp, g_hp]     = zp2sos(z_hp, p_hp, k_hp);

% Wskaźniki przyspieszenia
acc_rms_0  = rms(z0_g);                  acc_rms_6  = rms(z6_g);
acc_peak_0 = max(abs(z0_g));             acc_peak_6 = max(abs(z6_g));
acc_p2p_0  = max(z0_g) - min(z0_g);      acc_p2p_6  = max(z6_g) - min(z6_g);
cf_0       = acc_peak_0 / acc_rms_0;     cf_6       = acc_peak_6 / acc_rms_6;
kurt_0     = kurtosis(z0_g);             kurt_6     = kurtosis(z6_g);

% Prędkość i przemieszczenie w paśmie ISO 10–1000 Hz
v0_iso = filtfilt(sos_hp, g_hp, cumtrapz(t0, filtfilt(sos_lp, g_lp, z0_ms2)) * 1000);
v6_iso = filtfilt(sos_hp, g_hp, cumtrapz(t6, filtfilt(sos_lp, g_lp, z6_ms2)) * 1000);

iso_vrms_0 = rms(v0_iso);                iso_vrms_6 = rms(v6_iso);
v_peak_0   = max(abs(v0_iso));           v_peak_6   = max(abs(v6_iso));

x0_iso = filtfilt(sos_hp, g_hp, cumtrapz(t0, v0_iso / 1000) * 1e6);
x6_iso = filtfilt(sos_hp, g_hp, cumtrapz(t6, v6_iso / 1000) * 1e6);
x_rms_0 = rms(x0_iso);                   x_rms_6 = rms(x6_iso);

% Parametry widmowe FFT
f0 = (0:floor(N0/2))' * (fs / N0);
mag0 = abs(fft(z0_g .* hann(N0))) / sum(hann(N0)) * 2;
mag0 = mag0(1:length(f0)); mag0(1) = mag0(1) / 2;

f6 = (0:floor(N6/2))' * (fs / N6);
mag6 = abs(fft(z6_g .* hann(N6))) / sum(hann(N6)) * 2;
mag6 = mag6(1:length(f6)); mag6(1) = mag6(1) / 2;

idx_r0 = find(f0 >= 140 & f0 <= 175);
[a_rot0, p_r0] = max(mag0(idx_r0));  f_rot0 = f0(idx_r0(p_r0));

idx_r6 = find(f6 >= 140 & f6 <= 175);
[a_rot6, p_r6] = max(mag6(idx_r6));  f_rot6 = f6(idx_r6(p_r6));

idx_1k0 = find(f0 >= 10 & f0 <= 1000);
[a_dom0, p_d0] = max(mag0(idx_1k0)); f_dom0 = f0(idx_1k0(p_d0));

idx_1k6 = find(f6 >= 10 & f6 <= 1000);
[a_dom6, p_d6] = max(mag6(idx_1k6)); f_dom6 = f6(idx_1k6(p_d6));

% Rozkład energii w podpasmach (Parseval)
[udzialy_L0, ~] = oblicz_pasma_energii(z0_g, fs);
[udzialy_L6, ~] = oblicz_pasma_energii(z6_g, fs);

nazwyParametrow = { ...
    'Przyspieszenie RMS [g]'; ...
    'Przyspieszenie Peak [g]'; ...
    'Przyspieszenie Peak-to-Peak [g]'; ...
    'Współczynnik szczytu (Crest Factor) [-]'; ...
    'Kurtoza [-]'; ...
    'Normowa prędkość ISO_VRMS (10-1000 Hz) [mm/s]'; ...
    'Prędkość szczytowa v_Peak (10-1000 Hz) [mm/s]'; ...
    'Przemieszczenie skuteczne x_RMS (10-1000 Hz) [um]'; ...
    'Częstotliwość obrotowa wirnika f_wirnik [Hz]'; ...
    'Prędkość obrotowa wirnika [RPM]'; ...
    'Częstotliwość wału wyjściowego f_wyj [Hz]'; ...
    'Amplituda składowej obrotowej 1X [g]'; ...
    'Częstotliwość dominującego piku (10-1000 Hz) [Hz]'; ...
    'Amplituda dominującego piku (10-1000 Hz) [g]'};

wartosci_L0 = [acc_rms_0; acc_peak_0; acc_p2p_0; cf_0; kurt_0; ...
               iso_vrms_0; v_peak_0; x_rms_0; f_rot0; f_rot0*60; ...
               f_rot0/18.75; a_rot0; f_dom0; a_dom0];

wartosci_L6 = [acc_rms_6; acc_peak_6; acc_p2p_6; cf_6; kurt_6; ...
               iso_vrms_6; v_peak_6; x_rms_6; f_rot6; f_rot6*60; ...
               f_rot6/18.75; a_rot6; f_dom6; a_dom6];

zmiana_proc = (wartosci_L6 - wartosci_L0) ./ abs(wartosci_L0) * 100;

tabelaPodsumowanie = table(nazwyParametrow, round(wartosci_L0, 4), round(wartosci_L6, 4), round(zmiana_proc, 1), ...
    'VariableNames', {'Parametr_Diagnostyczny', 'L0_Bieg_Jalowy', 'L6_Pelne_Obciazenie', 'Zmiana_proc'});

disp('================================================================================');
disp('=== KROK 8: ZBIORCZE PODSUMOWANIE DIAGNOSTYCZNE L0 vs L6 (OŚ Z, 0–1000 Hz) ===');
disp('================================================================================');
disp(tabelaPodsumowanie);

% Wykres 8.1: Zbiorcza karta diagnostyczna L0 vs L6
figure('Name', 'Krok 8.1 - Zbiorcza karta diagnostyczna L0 vs L6 (Oś Z, 0-1000 Hz)', 'Position', [80, 70, 1340, 740]);

subplot(2, 2, 1);
etykietyWsk = {'RMS [g]', 'Peak [g]', 'Crest Factor / 10', 'Kurtoza / 10', 'ISO\_VRMS [mm/s]'};
daneL0_bar  = [acc_rms_0, acc_peak_0, cf_0/10, kurt_0/10, iso_vrms_0];
daneL6_bar  = [acc_rms_6, acc_peak_6, cf_6/10, kurt_6/10, iso_vrms_6];
b1 = bar(1:5, [daneL0_bar; daneL6_bar]');
b1(1).FaceColor = [0.2 0.85 1.0];
b1(2).FaceColor = [1.0 0.45 0.2];
grid on; ylim([0 1.05]);
xticks(1:5); xticklabels(etykietyWsk);
title('1) Porównanie głównych wskaźników drganiowych (L0 vs L6)');
ylabel('Wartość wskaźnika (CF i Kurtoza x0.1)');
legend({'L0 (bieg jałowy)', 'L6 (pełne obciążenie)'}, 'Location', 'northwest');

subplot(2, 2, 2);
pasmaNazwy = {'10–100 Hz\n(wał wyj.)', '100–250 Hz\n(wirnik 1X)', '250–500 Hz\n(pasek / harm.)', '500–1000 Hz\n(zazębienie)'};
b2 = bar(1:4, [udzialy_L0; udzialy_L6]');
b2(1).FaceColor = [0.2 0.85 1.0];
b2(2).FaceColor = [1.0 0.45 0.2];
grid on; ylim([0 95]);
xticks(1:4); xticklabels(pasmaNazwy);
title('2) Przesunięcie energii drgań między podpasmami (10–1000 Hz)');
ylabel('Udział w całkowitej energii drgań [%]');
legend({'L0 (bieg jałowy)', 'L6 (pełne obciążenie)'}, 'Location', 'northwest');

subplot(2, 2, 3);
plot(f0, mag0, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.1, 'DisplayName', 'L0 (bieg jałowy)'); hold on;
plot(f6, mag6, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.1, 'DisplayName', 'L6 (pełne obciążenie)');
plot(f_rot0, a_rot0, 'o', 'Color', [0.2 0.95 0.55], 'MarkerSize', 7, 'LineWidth', 1.6, ...
    'DisplayName', sprintf('Wirnik L0: %.1f Hz (%.4f g)', f_rot0, a_rot0));
plot(f_dom6, a_dom6, 's', 'Color', [1.0 0.85 0.1], 'MarkerSize', 7, 'LineWidth', 1.6, ...
    'DisplayName', sprintf('Zazębienie L6: %.1f Hz (%.4f g)', f_dom6, a_dom6));
grid on; xlim([0 1000]); ylim([0 0.07]);
title('3) Widmo FFT (0–1000 Hz): spadek obrotów i wzrost zazębienia');
xlabel('Częstotliwość [Hz]'); ylabel('Amplituda Z [g]');
legend('show', 'Location', 'northeast');

subplot(2, 2, 4);
b4 = bar([1, 2], [iso_vrms_0, iso_vrms_6], 0.45);
b4.FaceColor = 'flat';
b4.CData(1, :) = [0.2 0.85 1.0];
b4.CData(2, :) = [1.0 0.45 0.2];
hold on;
yline(0.71, '-.', 'Color', [0.85 0.55 1.0], 'LineWidth', 1.5, 'DisplayName', 'Granica Strefy A wg ISO 10816-1 Klasa I (0.71 mm/s)');
yline(1.40, '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.7, 'DisplayName', 'Granica Strefy A wg ISO 10816-3 (1.40 mm/s)');
yline(2.80, ':',  'Color', [1.0 0.85 0.1],  'LineWidth', 1.7, 'DisplayName', 'Granica Strefy B wg ISO 10816-3 (2.80 mm/s)');
grid on; xlim([0.4 2.6]); ylim([0 3.2]);
xticks([1 2]); xticklabels({'L0 (bieg jałowy)', 'L6 (pełne obciążenie)'});
title('4) Klasyfikacja stanu technicznego wg normy ISO 10816');
ylabel('ISO\_VRMS [mm/s]');
legend('show', 'Location', 'northwest');

sgtitle('KOŃCOWA SYNTEZA DIAGNOSTYCZNA ZESPOŁU NAPĘDOWEGO: L0 vs L6 (Oś Z, 0–1000 Hz)');



%% KROK 9 (DODATEK): IDENTYFIKACJA KINEMATYKI I PRZEŁOŻENIA PRZEKŁADNI Z SYGNAŁU DRGAŃ
% Wykorzystuje f_rot0, f_rot6 (z Kroku 2) oraz widma obwiedni f_env0, f_env6 (z Kroku 7)

% 1. Automatyczne odczytanie częstotliwości wału wyjściowego z widma obwiedni [6–11 Hz]
idx_wyj0 = find(f_env0 >= 6 & f_env0 <= 11);
[a_wyj0_env, p_w0] = max(mag_env0(idx_wyj0));
f_wyj0_meas = f_env0(idx_wyj0(p_w0));

idx_wyj6 = find(f_env6 >= 6 & f_env6 <= 11);
[a_wyj6_env, p_w6] = max(mag_env6(idx_wyj6));
f_wyj6_meas = f_env6(idx_wyj6(p_w6));

% 2. Identyfikacja rzeczywistego przełożenia całkowitego przekładni (i = f_wirnik / f_wyj)
i_katalog = (25 * 30 * 30) / (10 * 10 * 12); % 18.75 (3-stopniowa przekładnia Pololu)
i_meas_L0 = f_rot0 / f_wyj0_meas;
i_meas_L6 = f_rot6 / f_wyj6_meas;

blad_i_L0 = abs(i_meas_L0 - i_katalog) / i_katalog * 100;
blad_i_L6 = abs(i_meas_L6 - i_katalog) / i_katalog * 100;

fprintf('\n================================================================================\n');
fprintf('=== KROK 9 (DODATEK): IDENTYFIKACJA PRZEŁOŻENIA I KINEMATYKI PRZEKŁADNI ===\n');
fprintf('================================================================================\n');
fprintf('Przełożenie katalogowe Pololu: i_kat = %.2f (struktura: (25*30*30)/(10*10*12))\n', i_katalog);
fprintf('L0 (bieg jałowy):      f_wirnik = %.2f Hz | f_wyj = %.2f Hz -> i_zmierzone = %.2f (błąd %.2f%%)\n', ...
    f_rot0, f_wyj0_meas, i_meas_L0, blad_i_L0);
fprintf('L6 (pełne obciążenie): f_wirnik = %.2f Hz | f_wyj = %.2f Hz -> i_zmierzone = %.2f (błąd %.2f%%)\n', ...
    f_rot6, f_wyj6_meas, i_meas_L6, blad_i_L6);

% 3. Obliczenie częstotliwości wszystkich wałów i zazębień (GMF) dla 3 stopni przekładni (L6)
% Stopień 1: z1 = 10 -> z2 = 25 (i1 = 2.5)
% Stopień 2: z3 = 10 -> z4 = 30 (i2 = 3.0)
% Stopień 3: z5 = 12 -> z6 = 30 (i3 = 2.5)
f_wal1_L6 = f_rot6;                % Wał wirnika (wejściowy)
f_wal2_L6 = f_wal1_L6 / (25/10);   % Wał pośredni 1
f_wal3_L6 = f_wal2_L6 / (30/10);   % Wał pośredni 2
f_wal4_L6 = f_wal3_L6 / (30/12);   % Wał wyjściowy (teoretycznie z i_kat)

% Częstotliwości zazębienia (GMF = z * f_walu) oraz kluczowe harmoniczne w paśmie 0-1000 Hz
f_GMF1    = 10 * f_wal1_L6;        % ~1503.3 Hz (poza pasmem czujnika > 1000 Hz)
f_GMF2    = 10 * f_wal2_L6;        % ~601.3 Hz (II stopień)
f_GMF3    = 12 * f_wal3_L6;        % ~240.5 Hz (III stopień)
f_GMF3_3x = 3 * f_GMF3;            % ~721.6 Hz (3. harmoniczna III stopnia)

% Wyszukanie najbliższych pików w widmie FFT (tolerancja +/- 2.5 Hz)
[f_det_GMF3,    a_det_GMF3]    = deal_peak(f6, mag6, f_GMF3, 2.5);
[f_det_GMF2,    a_det_GMF2]    = deal_peak(f6, mag6, f_GMF2, 2.5);
[f_det_GMF3_3x, a_det_GMF3_3x] = deal_peak(f6, mag6, f_GMF3_3x, 2.5);

opisElementow = { ...
    'Wał wirnika (1X)'; ...
    'Wał wyjściowy (demodulacja obwiedni)'; ...
    'Zazębienie III stopnia (1x GMF3, z=12)'; ...
    'Zazębienie II stopnia (1x GMF2, z=10)'; ...
    '3. harmoniczna zazębienia III st. (3x GMF3)'; ...
    'Zazębienie I stopnia (1x GMF1, z=10)'};

f_teoret = [f_wal1_L6; f_wal4_L6; f_GMF3; f_GMF2; f_GMF3_3x; f_GMF1];
f_zmierz = [f_rot6; f_wyj6_meas; f_det_GMF3; f_det_GMF2; f_det_GMF3_3x; NaN];
amp_zm   = [a_rot6; a_wyj6_env; a_det_GMF3; a_det_GMF2; a_det_GMF3_3x; NaN];
uwagi    = {'W paśmie (niewyważenie 1X)'; 'Wykryte w obwiedni 400-1000 Hz'; ...
            'W paśmie czujnika'; 'W paśmie czujnika'; ...
            'Dominanta widma L6'; 'Poza pasmem czujnika (>1000 Hz)'};

tabelaPrzekladni = table(opisElementow, round(f_teoret, 2), round(f_zmierz, 2), round(amp_zm, 4), uwagi, ...
    'VariableNames', {'Element_Przekladni', 'f_Teoretyczna_Hz', 'f_Zmierzona_Hz', 'Amplituda_L6_g', 'Status'});
disp('=== TABELA KINEMATYCZNA PRZEKŁADNI POLOLU 18.75:1 (STAN L6) ===');
disp(tabelaPrzekladni);

% Wykres 9.1: Zbiorczy wykres identyfikacji przekładni do pracy inżynierskiej
figure('Name', 'Krok 9.1 - Identyfikacja przełożenia i częstotliwości zazębienia przekładni (Dodatek)', ...
       'Position', [80, 70, 1340, 740]);

% Panel 1A: Widmo obwiedni Hilberta z zaznaczonym f_wyj dla L0 i L6
subplot(2, 2, 1);
plot(f_env0, mag_env0, 'Color', [0.2 0.85 1.0], 'LineWidth', 1.2, 'DisplayName', 'Widmo obwiedni - L0'); hold on;
plot(f_env6, mag_env6, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.3, 'DisplayName', 'Widmo obwiedni - L6');
plot(f_wyj0_meas, a_wyj0_env, 'o', 'Color', [0.2 0.95 0.55], 'MarkerSize', 7, 'LineWidth', 1.6, ...
    'DisplayName', sprintf('f_{wyj} (L0) = %.2f Hz', f_wyj0_meas));
plot(f_wyj6_meas, a_wyj6_env, 's', 'Color', [1.0 0.85 0.1], 'MarkerSize', 7, 'LineWidth', 1.6, ...
    'DisplayName', sprintf('f_{wyj} (L6) = %.2f Hz', f_wyj6_meas));
grid on; xlim([2 30]);
title('1A) Identyfikacja f_{wyj} z widma obwiedni Hilberta (pasmo 400–1000 Hz)');
xlabel('Częstotliwość modulująca [Hz]'); ylabel('Amplituda obwiedni [g]');
legend('show', 'Location', 'northeast');

% Panel 1B: Porównanie zidentyfikowanego przełożenia z katalogowym i_kat = 18.75
subplot(2, 2, 2);
b_ratio = bar([1, 2], [i_meas_L0, i_meas_L6], 0.42);
b_ratio.FaceColor = 'flat';
b_ratio.CData(1, :) = [0.2 0.85 1.0];
b_ratio.CData(2, :) = [1.0 0.45 0.2];
hold on;
yline(i_katalog, '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.8, ...
    'DisplayName', sprintf('Przełożenie katalogowe i_{kat} = %.2f', i_katalog));
text(1, i_meas_L0 + 0.6, sprintf('i = %.2f\n(błąd %.2f%%)', i_meas_L0, blad_i_L0), ...
    'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'Color', [0.2 0.85 1.0]);
text(2, i_meas_L6 + 0.6, sprintf('i = %.2f\n(błąd %.2f%%)', i_meas_L6, blad_i_L6), ...
    'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'Color', [1.0 0.45 0.2]);
grid on; xlim([0.4 2.6]); ylim([0 23]);
xticks([1 2]); xticklabels({'L0 (bieg jałowy)', 'L6 (pełne obciążenie)'});
title('1B) Weryfikacja przełożenia przekładni i = f_{wirnik} / f_{wyj}');
ylabel('Przełożenie przekładni i [-]');
legend('show', 'Location', 'southeast');

% Panel 2: Mapa częstotliwości charakterystycznych 3-stopniowej przekładni na tle widma FFT (L6)
subplot(2, 1, 2);
plot(f6, mag6, 'Color', [1.0 0.45 0.2], 'LineWidth', 1.1, 'DisplayName', 'Widmo FFT - L6 (pełne obciążenie)'); hold on;
xline(f_rot6,    '--', 'Color', [0.2 0.85 1.0],  'LineWidth', 1.4, 'DisplayName', sprintf('Wirnik 1X = %.2f Hz', f_rot6));
xline(f_GMF3,    '--', 'Color', [0.2 0.95 0.55], 'LineWidth', 1.4, 'DisplayName', sprintf('1x GMF3 (III st., z=12) = %.2f Hz', f_GMF3));
xline(f_GMF2,    '--', 'Color', [0.85 0.55 1.0], 'LineWidth', 1.4, 'DisplayName', sprintf('1x GMF2 (II st., z=10) = %.2f Hz', f_GMF2));
xline(f_GMF3_3x, '--', 'Color', [1.0 0.85 0.1],  'LineWidth', 1.6, 'DisplayName', sprintf('3x GMF3 (dominanta) = %.2f Hz', f_GMF3_3x));
grid on; xlim([0 1000]); ylim([0 0.072]);
title('2) Mapa kinematyczna 3-stopniowej przekładni Pololu 18.75:1 na tle widma FFT (L6, Oś Z)');
xlabel('Częstotliwość [Hz]'); ylabel('Amplituda Z [g]');
legend('show', 'Location', 'northwest');

sgtitle('IDENTYFIKACJA PARAMETRÓW KINEMATYCZNYCH PRZEKŁADNI Z SYGNAŁU DRGAŃ (DODATEK)');


%% ========================================================================
% funkcje 
%% ========================================================================

function [udzialy_proc, rms_pasma] = oblicz_pasma_energii(sig_g, fs)
    N = length(sig_g);
    Y = fft(sig_g) / N;
    f_vec = (0:floor(N/2))' * (fs / N);
    P_one = (abs(Y(1:length(f_vec))).^2) * 2;
    P_one(1) = P_one(1) / 2;
    if mod(N, 2) == 0
        P_one(end) = P_one(end) / 2;
    end
    
    e_calosc = sum(P_one(f_vec >= 10 & f_vec <= 1000));
    granice = [10, 100; 100, 250; 250, 500; 500, 1000];
    udzialy_proc = zeros(1, 4);
    rms_pasma    = zeros(1, 4);
    
    for i = 1:4
        if i < 4
            idx = (f_vec >= granice(i, 1)) & (f_vec < granice(i, 2));
        else
            idx = (f_vec >= granice(i, 1)) & (f_vec <= granice(i, 2));
        end
        e_p = sum(P_one(idx));
        udzialy_proc(i) = (e_p / e_calosc) * 100;
        rms_pasma(i)    = sqrt(e_p);
    end
end

function vrms_mm = deal_vrms_fd(a_ms2, fs, f_low, f_high)
    N = length(a_ms2);
    Y = fft(a_ms2) / N;
    f_vec = (0:floor(N/2))' * (fs / N);
    A_mag = abs(Y(1:length(f_vec))) * 2;
    A_mag(1) = A_mag(1) / 2;
    if mod(N, 2) == 0
        A_mag(end) = A_mag(end) / 2;
    end
    idx = (f_vec >= f_low) & (f_vec <= f_high);
    V_amp_mm = (A_mag(idx) ./ (2 * pi * f_vec(idx))) * 1000;
    vrms_mm = sqrt(sum((V_amp_mm / sqrt(2)).^2));
end

function [f_p, a_p] = deal_peak(f_vec, mag_vec, f_cel, tol)
    idx = find(f_vec >= (f_cel - tol) & f_vec <= (f_cel + tol));
    if isempty(idx)
        f_p = NaN; a_p = NaN;
    else
        [a_p, pos] = max(mag_vec(idx));
        f_p = f_vec(idx(pos));
    end
end
