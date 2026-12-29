%% 实验二：离散信号的谱分析 —— 全部7题 MATLAB 仿真主程序
% 运行环境：MATLAB（自动导出高清结果图与控制台数据日志）
clear; clc; close all;

out_dir = fullfile(fileparts(mfilename('fullpath')), 'figures');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

log_file = fullfile(out_dir, 'exp2_console_output.txt');
if exist(log_file, 'file'), delete(log_file); end
diary(log_file);

% 统一绘图默认字体与清晰度
set(0, 'DefaultAxesFontName', 'SimHei');
set(0, 'DefaultTextFontName', 'SimHei');
set(0, 'DefaultAxesFontSize', 10);

%% ==================== 第 1 题：共轭对称与共轭反对称分解 ====================
fprintf('=== 第 1 题：x(n) = 10*(0.8).^n (0<=n<=10) 圆周共轭对称/反对称分解 ===\n');
N1 = 11;
n1 = 0:N1-1;
x1 = 10 * (0.8).^n1;
% 圆周反转索引 (-n) mod N
n_rev = mod(-n1, N1);
x1_rev = conj(x1(n_rev + 1));
xec = 0.5 * (x1 + x1_rev);   % 圆周共轭对称（偶）部分
xoc = 0.5 * (x1 - x1_rev);   % 圆周共轭反对称（奇）部分
err_recon = max(abs(x1 - (xec + xoc)));

X1_dft = my_dft(x1, N1);
Xec_dft = my_dft(xec, N1);
Xoc_dft = my_dft(xoc, N1);
err_real = max(abs(real(X1_dft) - real(Xec_dft)));
err_imag = max(abs(imag(X1_dft) - imag(Xoc_dft)));
fprintf('重构最大误差 max|x - (xec+xoc)| = %.3e\n', err_recon);
fprintf('DFT实部验证误差 max|Re{DFT[x]} - DFT[xec]| = %.3e\n', err_real);
fprintf('DFT虚部验证误差 max|Im{DFT[x]} - Im{DFT[xoc]}| = %.3e\n\n', err_imag);

f1 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 820 520]);
subplot(2,2,1); stem(n1, x1, 'filled', 'LineWidth', 1.2); grid on;
title('原序列 x(n) = 10 \times 0.8^n'); xlabel('n'); ylabel('x(n)'); xlim([-0.5 10.5]);
subplot(2,2,2); stem(n1, xec, 'filled', 'LineWidth', 1.2); grid on;
title('圆周共轭对称分量 x_{ec}(n)'); xlabel('n'); ylabel('x_{ec}(n)'); xlim([-0.5 10.5]);
subplot(2,2,3); stem(n1, xoc, 'filled', 'LineWidth', 1.2); grid on;
title('圆周共轭反对称分量 x_{oc}(n)'); xlabel('n'); ylabel('x_{oc}(n)'); xlim([-0.5 10.5]);
subplot(2,2,4); stem(n1, xec + xoc, 'filled', 'LineWidth', 1.2); grid on;
title('重构序列 x_{ec}(n) + x_{oc}(n)'); xlabel('n'); ylabel('x(n)'); xlim([-0.5 10.5]);
exportgraphics(f1, fullfile(out_dir, 'fig1_a_decomp.png'), 'Resolution', 220);
close(f1);

f1b = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 820 480]);
k1 = 0:N1-1;
subplot(2,2,1); stem(k1, real(X1_dft), 'filled', 'LineWidth', 1.2); grid on;
title('Re\{DFT[x(n)]\}'); xlabel('k'); ylabel('幅值'); xlim([-0.5 10.5]);
subplot(2,2,2); stem(k1, imag(X1_dft), 'filled', 'LineWidth', 1.2); grid on;
title('Im\{DFT[x(n)]\}'); xlabel('k'); ylabel('幅值'); xlim([-0.5 10.5]);
subplot(2,2,3); stem(k1, real(Xec_dft), 'filled', 'LineWidth', 1.2); grid on;
title('DFT[x_{ec}(n)]（实部）'); xlabel('k'); ylabel('幅值'); xlim([-0.5 10.5]);
subplot(2,2,4); stem(k1, imag(Xoc_dft), 'filled', 'LineWidth', 1.2); grid on;
title('Im\{DFT[x_{oc}(n)]\}（虚部）'); xlabel('k'); ylabel('幅值'); xlim([-0.5 10.5]);
exportgraphics(f1b, fullfile(out_dir, 'fig1_b_dft_sym.png'), 'Resolution', 220);
close(f1b);

%% ==================== 第 2 题：8 点循环卷积 ====================
fprintf('=== 第 2 题：循环卷积 X1=[1 3 5 7 9], X2=[2 4 6 8 10], N=8 ===\n');
X1_seq = [1 3 5 7 9];
X2_seq = [2 4 6 8 10];
N2 = 8;
x1_pad = [X1_seq, zeros(1, N2 - length(X1_seq))];
x2_pad = [X2_seq, zeros(1, N2 - length(X2_seq))];
y_circ = real(my_idft(my_dft(x1_pad, N2) .* my_dft(x2_pad, N2), N2));
y_cconv = cconv(X1_seq, X2_seq, N2);
y_lin = conv(X1_seq, X2_seq);
fprintf('DFT/IDFT 8点循环卷积结果: '); fprintf('%g ', round(y_circ, 6)); fprintf('\n');
fprintf('cconv 验证结果:           '); fprintf('%g ', round(y_cconv, 6)); fprintf('\n');
fprintf('线性卷积参考(9点):        '); fprintf('%g ', y_lin); fprintf('\n\n');

f2 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 780 340]);
subplot(1,2,1); stem(0:N2-1, y_circ, 'filled', 'LineWidth', 1.4); grid on;
title('8 点循环卷积 y_c(n)'); xlabel('n'); ylabel('幅度'); xlim([-0.5 7.5]); ylim([0 180]);
for idx = 1:N2
    text(idx-1, y_circ(idx)+7, num2str(round(y_circ(idx))), 'HorizontalAlignment', 'center', 'FontSize', 9);
end
subplot(1,2,2); stem(0:length(y_lin)-1, y_lin, 'filled', 'LineWidth', 1.4, 'Color', [0.85 0.33 0.1]); grid on;
title('线性卷积对照 y_l(n)（长度 9）'); xlabel('n'); ylabel('幅度'); xlim([-0.5 8.5]); ylim([0 180]);
for idx = 1:length(y_lin)
    text(idx-1, y_lin(idx)+7, num2str(y_lin(idx)), 'HorizontalAlignment', 'center', 'FontSize', 9);
end
exportgraphics(f2, fullfile(out_dir, 'fig2_circ_conv.png'), 'Resolution', 220);
close(f2);

%% ==================== 第 3 题：补零序列的 DFT ====================
fprintf('=== 第 3 题：x(n)=R_5(n) 的 DTFT 及补零至 20 点的 DFT ===\n');
n3 = 0:4;
x3 = ones(1, 5);
w3 = linspace(0, 2*pi, 1000);
X3_dtft = x3 * exp(-1j * n3' * w3);
N3_pad = 20;
x3_pad = [x3, zeros(1, N3_pad - length(x3))];
X3_dft20 = my_dft(x3_pad, N3_pad);
fprintf('20点补零DFT前6点幅值 |X(0..5)|: ');
fprintf('%.4f ', abs(X3_dft20(1:6))); fprintf('\n\n');

f3 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 820 500]);
subplot(2,2,1); stem(n3, x3, 'filled', 'LineWidth', 1.2); grid on;
title('原序列 x(n) = R_5(n)'); xlabel('n'); ylabel('x(n)'); xlim([-0.5 4.5]); ylim([0 1.25]);
subplot(2,2,2); plot(w3/pi, abs(X3_dtft), 'LineWidth', 1.4); grid on;
title('原序列 DTFT 幅频特性 |X(e^{j\omega})|'); xlabel('\omega / \pi'); ylabel('|X(e^{j\omega})|'); xlim([0 2]); ylim([0 5.5]);
subplot(2,2,3); stem(0:N3_pad-1, x3_pad, 'filled', 'LineWidth', 1.2); grid on;
title('补零至 20 点序列 x_p(n)'); xlabel('n'); ylabel('x_p(n)'); xlim([-0.5 19.5]); ylim([0 1.25]);
subplot(2,2,4); hold on; grid on;
plot(w3/(2*pi)*N3_pad, abs(X3_dtft), '--', 'Color', [0.7 0.7 0.7], 'LineWidth', 1.1);
stem(0:N3_pad-1, abs(X3_dft20), 'filled', 'LineWidth', 1.2);
title('20 点补零 DFT 幅度谱 |X(k)|（虚线为 DTFT 包络）'); xlabel('k'); ylabel('|X(k)|'); xlim([-0.5 19.5]); ylim([0 5.5]);
exportgraphics(f3, fullfile(out_dir, 'fig3_zero_pad.png'), 'Resolution', 220);
close(f3);

%% ==================== 第 4 题：N 点 DFT 的物理意义 (R_4(n)) ====================
fprintf('=== 第 4 题：x(n)=R_4(n) 的 DTFT 及 N=8、N=16 点 DFT ===\n');
x4 = ones(1, 4);
n4 = 0:3;
w4 = linspace(0, 2*pi, 1000);
X4_dtft = x4 * exp(-1j * n4' * w4);
X4_8  = my_dft([x4, zeros(1, 8-4)], 8);
X4_16 = my_dft([x4, zeros(1, 16-4)], 16);
% 清理接近0处的浮点相位噪声便于展示
ang4_8 = angle(X4_8); ang4_8(abs(X4_8) < 1e-10) = 0;
ang4_16 = angle(X4_16); ang4_16(abs(X4_16) < 1e-10) = 0;

fprintf('8点DFT幅值:  '); fprintf('%.4f ', abs(X4_8)); fprintf('\n');
fprintf('8点DFT相位:  '); fprintf('%.4f ', ang4_8); fprintf('\n');
fprintf('16点DFT幅值: '); fprintf('%.4f ', abs(X4_16)); fprintf('\n');
fprintf('16点DFT相位: '); fprintf('%.4f ', ang4_16); fprintf('\n\n');

f4 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 840 520]);
subplot(2,2,1); hold on; grid on;
plot(w4/pi, abs(X4_dtft), 'Color', [0.65 0.65 0.65], 'LineWidth', 1.3);
stem((0:7)*2/8, abs(X4_8), 'filled', 'LineWidth', 1.3);
title('N = 8 点 DFT 与 DTFT 幅频对比'); xlabel('\omega / \pi'); ylabel('幅值'); xlim([0 2]); ylim([0 4.4]);
legend('DTFT |X(e^{j\omega})|', '8点 DFT |X(k)|', 'Location', 'north');

subplot(2,2,2); hold on; grid on;
plot(w4/pi, abs(X4_dtft), 'Color', [0.65 0.65 0.65], 'LineWidth', 1.3);
stem((0:15)*2/16, abs(X4_16), 'filled', 'LineWidth', 1.2);
title('N = 16 点 DFT 与 DTFT 幅频对比'); xlabel('\omega / \pi'); ylabel('幅值'); xlim([0 2]); ylim([0 4.4]);
legend('DTFT |X(e^{j\omega})|', '16点 DFT |X(k)|', 'Location', 'north');

subplot(2,2,3); hold on; grid on;
plot(w4/pi, angle(X4_dtft), 'Color', [0.65 0.65 0.65], 'LineWidth', 1.2);
stem((0:7)*2/8, ang4_8, 'filled', 'LineWidth', 1.3);
title('N = 8 点 DFT 相频特性'); xlabel('\omega / \pi'); ylabel('相位 (rad)'); xlim([0 2]); ylim([-3.5 3.5]);

subplot(2,2,4); hold on; grid on;
plot(w4/pi, angle(X4_dtft), 'Color', [0.65 0.65 0.65], 'LineWidth', 1.2);
stem((0:15)*2/16, ang4_16, 'filled', 'LineWidth', 1.2);
title('N = 16 点 DFT 相频特性'); xlabel('\omega / \pi'); ylabel('相位 (rad)'); xlim([0 2]); ylim([-3.5 3.5]);
exportgraphics(f4, fullfile(out_dir, 'fig4_dft_meaning.png'), 'Resolution', 220);
close(f4);

%% ==================== 第 5 题：用 DFT 对两序列进行谱分析 ====================
fprintf('=== 第 5 题：DFT 谱分析 ===\n');
% (1) x(n) = 3*sin(0.04*pi*n)*R_100(n)
N5a = 100;
n5a = 0:N5a-1;
x5a = 3 * sin(0.04 * pi * n5a);
X5a = my_dft(x5a, N5a);
ang5a = angle(X5a); ang5a(abs(X5a) < 1e-8) = 0;
[pk5a, idx5a] = max(abs(X5a));
fprintf('(1) 3sin(0.04*pi*n)R_100(n): 峰值 |X(k)| = %.4f 出现在 k = %d 与 k = %d\n', pk5a, idx5a-1, N5a-(idx5a-1));

f5a = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 820 460]);
subplot(2,1,1); stem(0:N5a-1, abs(X5a), 'filled', 'MarkerSize', 3.5, 'LineWidth', 1.1); grid on;
title('(1) x(n) = 3sin(0.04\pin)R_{100}(n) 的 100 点 DFT 幅度谱'); xlabel('k'); ylabel('|X(k)|'); xlim([-1 100]); ylim([0 165]);
subplot(2,1,2); stem(0:N5a-1, ang5a, 'filled', 'MarkerSize', 3.5, 'LineWidth', 1.1); grid on;
title('(1) 100 点 DFT 相位谱（已抑制零幅点噪声）'); xlabel('k'); ylabel('\angle X(k) (rad)'); xlim([-1 100]); ylim([-2.2 2.2]);
exportgraphics(f5a, fullfile(out_dir, 'fig5_a_dft.png'), 'Resolution', 220);
close(f5a);

% (2) x(n) = [1,1,1,1,0,0,0,0,0,0,0,0]
x5b = [1 1 1 1 0 0 0 0 0 0 0 0];
N5b = length(x5b);
X5b = my_dft(x5b, N5b);
ang5b = angle(X5b); ang5b(abs(X5b) < 1e-10) = 0;
fprintf('(2) 12点序列幅值 |X(0..11)|: '); fprintf('%.4f ', abs(X5b)); fprintf('\n\n');

f5b = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 820 460]);
subplot(2,1,1); stem(0:N5b-1, abs(X5b), 'filled', 'LineWidth', 1.3); grid on;
title('(2) x(n) = [1,1,1,1,0,0,0,0,0,0,0,0] 的 12 点 DFT 幅度谱'); xlabel('k'); ylabel('|X(k)|'); xlim([-0.5 11.5]); ylim([0 4.5]);
subplot(2,1,2); stem(0:N5b-1, ang5b, 'filled', 'LineWidth', 1.3); grid on;
title('(2) 12 点 DFT 相位谱'); xlabel('k'); ylabel('\angle X(k) (rad)'); xlim([-0.5 11.5]); ylim([-2.2 2.2]);
exportgraphics(f5b, fullfile(out_dir, 'fig5_b_dft.png'), 'Resolution', 220);
close(f5b);

%% ==================== 第 6 题：高密度频谱 vs 高分辨率频谱 ====================
fprintf('=== 第 6 题：x(n) = cos(0.48*pi*n) + cos(0.52*pi*n) ===\n');
% (1) 0 <= n <= 10 (11 点短序列) 及其补零至 100 点（高密度频谱）
n6_1 = 0:10;
x6_1 = cos(0.48*pi*n6_1) + cos(0.52*pi*n6_1);
X6_1_11  = my_dft(x6_1, length(n6_1));
X6_1_100 = my_dft([x6_1, zeros(1, 100 - length(n6_1))], 100);

% (2) 0 <= n <= 100 (101 点长序列，高分辨率频谱)
n6_2 = 0:100;
x6_2 = cos(0.48*pi*n6_2) + cos(0.52*pi*n6_2);
X6_2_101 = my_dft(x6_2, length(n6_2));
[pks6, locs6] = findpeaks(abs(X6_2_101(1:51)), 'MinPeakHeight', 20);
fprintf('(2) 0<=n<=100 时前一半频谱分辨出 %d 个主峰: k = ', length(locs6));
fprintf('%d (|X|=%.2f)  ', [locs6-1; pks6]); fprintf('\n\n');

f6 = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 840 540]);
subplot(2,2,1); stem(n6_1, x6_1, 'filled', 'LineWidth', 1.2); grid on;
title('(1) 0 \leq n \leq 10 时域序列（11 点）'); xlabel('n'); ylabel('x(n)'); xlim([-0.5 10.5]);
subplot(2,2,2); hold on; grid on;
plot((0:99)*2/100, abs(X6_1_100), '-', 'Color', [0.85 0.33 0.1], 'LineWidth', 1.3);
stem((0:10)*2/11, abs(X6_1_11), 'filled', 'LineWidth', 1.2);
title('(1) 11点DFT 与 补零至100点高密度谱（无法分辨双峰）'); xlabel('\omega / \pi'); ylabel('|X(k)|'); xlim([0 2]);
legend('补零100点(高密度)', '原始11点DFT', 'Location', 'north');

subplot(2,2,3); stem(n6_2, x6_2, 'filled', 'MarkerSize', 3, 'LineWidth', 0.9); grid on;
title('(2) 0 \leq n \leq 100 时域序列（101 点）'); xlabel('n'); ylabel('x(n)'); xlim([-1 101]);
subplot(2,2,4); stem((0:100)*2/101, abs(X6_2_101), 'filled', 'MarkerSize', 3.5, 'LineWidth', 1.1); grid on;
title('(2) 101 点 DFT 高分辨率谱（清晰分辨 0.48\pi 与 0.52\pi）'); xlabel('\omega / \pi'); ylabel('|X(k)|'); xlim([0 2]); ylim([0 58]);
exportgraphics(f6, fullfile(out_dir, 'fig6_res_vs_density.png'), 'Resolution', 220);
close(f6);

%% ==================== 第 7 题：利用 fft 逐个进行谱分析 ====================
fprintf('=== 第 7 题：利用 fft 对 x1, x2, x3, x4 进行谱分析 ===\n');
% x1, x2, x3 for N=8 and N=16
f7a = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 840 620]);
for col = 1:2
    N = 8 * col;
    n = 0:N-1;
    s1 = [ones(1,4), zeros(1, N-4)];
    s2 = cos(pi/4 * n);
    s3 = sin(pi/8 * n);
    S1 = abs(fft(s1, N));
    S2 = abs(fft(s2, N));
    S3 = abs(fft(s3, N));
    fprintf('N=%2d: max|FFT(x1)|=%.2f, max|FFT(x2)|=%.2f, max|FFT(x3)|=%.2f\n', N, max(S1), max(S2), max(S3));

    subplot(3,2, (1-1)*2 + col); stem(n, S1, 'filled', 'LineWidth', 1.2); grid on;
    title(sprintf('x_1(n) = R_4(n) 的 %d 点 FFT 幅度谱', N)); xlabel('k'); ylabel('|X_1(k)|'); xlim([-0.5 N-0.5]); ylim([0 4.5]);
    subplot(3,2, (2-1)*2 + col); stem(n, S2, 'filled', 'LineWidth', 1.2); grid on;
    title(sprintf('x_2(n) = cos(\\pin/4) 的 %d 点 FFT 幅度谱', N)); xlabel('k'); ylabel('|X_2(k)|'); xlim([-0.5 N-0.5]); ylim([0 9]);
    subplot(3,2, (3-1)*2 + col); stem(n, S3, 'filled', 'LineWidth', 1.2); grid on;
    title(sprintf('x_3(n) = sin(\\pin/8) 的 %d 点 FFT 幅度谱', N)); xlabel('k'); ylabel('|X_3(k)|'); xlim([-0.5 N-0.5]); ylim([0 9]);
end
exportgraphics(f7a, fullfile(out_dir, 'fig7_a_x123_fft.png'), 'Resolution', 220);
close(f7a);

% x4(t) = cos(8*pi*t) + cos(16*pi*t) + cos(20*pi*t), fs = 64 Hz, N = 16
fs = 64; Ts = 1/fs; N7 = 16;
n7 = 0:N7-1;
t7 = n7 * Ts;
x4_n = cos(8*pi*t7) + cos(16*pi*t7) + cos(20*pi*t7);
X4_fft = fft(x4_n, N7);
f_axis = (-N7/2 : N7/2-1) * (fs / N7);
X4_shift = abs(fftshift(X4_fft));
fprintf('x4(t) 16点FFT (df = %.1f Hz) 正频段 f=0..28 Hz 幅值:\n', fs/N7);
for idx = N7/2+1 : N7
    fprintf('  f = %4.1f Hz : |X4| = %.4f\n', f_axis(idx), X4_shift(idx));
end

f7b = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 820 350]);
subplot(1,2,1); stem(t7*1000, x4_n, 'filled', 'LineWidth', 1.3); grid on;
title('x_4(t) 采样序列（f_s = 64 Hz, N = 16）'); xlabel('时间 t (ms)'); ylabel('x_4(nT_s)');
subplot(1,2,2); stem(f_axis, X4_shift, 'filled', 'LineWidth', 1.3); grid on;
title('x_4(n) 的 16 点 FFT 双边幅度谱（\Deltaf = 4 Hz）'); xlabel('频率 f (Hz)'); ylabel('|X_4(f)|'); xlim([-34 32]); ylim([0 11.5]);
exportgraphics(f7b, fullfile(out_dir, 'fig7_b_x4_fft.png'), 'Resolution', 220);
close(f7b);

diary off;
fprintf('全部7题 MATLAB 仿真运行完成！\n');

%% 局部自定义 DFT / IDFT 函数（与指导书一致）
function Xk = my_dft(xn, N)
    n = 0:N-1;
    k = 0:N-1;
    WN = exp(-1j * 2 * pi / N);
    WNnk = WN .^ (n' * k);
    Xk = xn * WNnk;
end

function xn = my_idft(Xk, N)
    n = 0:N-1;
    k = 0:N-1;
    WN = exp(-1j * 2 * pi / N);
    WNnk = WN .^ (-(n' * k));
    xn = (Xk * WNnk) / N;
end
