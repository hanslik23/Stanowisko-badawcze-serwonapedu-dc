# Stanowisko badawcze do sterowania, identyfikacji parametrów i diagnostyki drgań serwonapędu DC

Repozytorium zawiera oprogramowanie wbudowane, aplikację komputerową HMI, skrypty obliczeniowe oraz dane pomiarowe zrealizowane w ramach pracy inżynierskiej na Wydziale Inżynierii Mechanicznej i Robotyki (WIMiR) AGH.

## Architektura stanowiska

* **Napęd i mechanika:** silnik prądu stałego Pololu 4751 z wbudowaną 3-stopniową przekładnią ($i = 18{,}75:1$) i enkoderem kwadraturowym, przekładnia pasowa ($1:3$) napędzająca prądnicę obciążoną zestawem 6 żarówek ($L_0\text{--}L_6$).
* **Sterowanie i stopień mocy:** mikrokontroler ESP32, pełny mostek H BTS7960, moduł przekaźników do skokowego zadawania obciążenia.
* **Pomiary elektryczne i drganiowe:**
  * czujnik prądu i mocy **INA219** (magistrala $\text{I}^2\text{C}$),
  * akcelerometr MEMS **ADXL345** (monitoring poziomu drgań w czasie rzeczywistym),
  * referencyjny 3-osiowy akcelerometr MEMS **AVS1003LF** ($f_s = 4000\text{ Hz}$, pasmo $0\text{--}1000\text{ Hz}$).

## Zawartość repozytorium

* `firmware-esp32/` – oprogramowanie mikrokontrolera ESP32 (obsługa przerwań enkodera, dyskretne regulatory P, PI, PID z zabezpieczeniem *anti-windup*, ramka komunikacji UART).
* `hmi-qt/` – aplikacja desktopowa w środowisku Qt do wizualizacji przebiegów w czasie rzeczywistym, zmiany nastaw regulatorów oraz rejestracji pomiarów.
* `matlab-analiza/` – skrypty przetwarzania danych w środowisku MATLAB oraz surowe pliki pomiarowe `Measurement_RAW_P100_L0.csv`–`L6.csv`.
  * `AVS1003LF_ANALIZA.m` – kompletna analiza drgań w osi Z: wstępna filtracja, wyznaczanie wskaźników czasowych (RMS, Peak, Crest Factor, kurtoza), ocena prędkości skutecznej $\text{ISO\_VRMS}$ ($10\text{--}1000\text{ Hz}$) według normy ISO 10816, widmo FFT, spektrogram STFT oraz demodulacja obwiedni (transformata Hilberta) do weryfikacji przełożenia przekładni.