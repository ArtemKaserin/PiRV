#include <cuda_runtime.h>
#include <iostream>
#include <random>
#include <chrono>

const int N = 1000000;
const float K = 2.5f;

__global__ void scaleVector(const float* d_A, float* d_B, int n, float k) {
    int idx = threadIdx.x + blockIdx.x * blockDim.x;
    if (idx < n) d_B[idx] = d_A[idx] * k;
}

void scaleCPU(const float* h_A, float* h_B, int n, float k) {
    for (int i = 0; i < n; ++i) h_B[i] = h_A[i] * k;
}

int main() {
    std::random_device rd;
    std::mt19937 gen(rd());
    std::uniform_real_distribution<float> dist(1.0f, 100.0f);

    float* h_A = new float[N];
    float* h_B_cpu = new float[N];
    float* h_B_gpu = new float[N];
    for (int i = 0; i < N; ++i) h_A[i] = dist(gen);

    auto start = std::chrono::high_resolution_clock::now();
    scaleCPU(h_A, h_B_cpu, N, K);
    auto end = std::chrono::high_resolution_clock::now();
    auto cpu_time = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();

    float* d_A, * d_B;
    cudaMalloc(&d_A, N * sizeof(float));
    cudaMalloc(&d_B, N * sizeof(float));
    cudaMemcpy(d_A, h_A, N * sizeof(float), cudaMemcpyHostToDevice);

    int threads = 256;
    int blocks = (N + threads - 1) / threads;
    start = std::chrono::high_resolution_clock::now();
    scaleVector << <blocks, threads >> > (d_A, d_B, N, K);
    cudaDeviceSynchronize();
    end = std::chrono::high_resolution_clock::now();
    auto gpu_time = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();

    cudaMemcpy(h_B_gpu, d_B, N * sizeof(float), cudaMemcpyDeviceToHost);

    bool ok = true;
    for (int i = 0; i < 100; ++i) {
        if (std::abs(h_B_cpu[i] - h_B_gpu[i]) > 1e-6) { ok = false; break; }
    }

    std::cout << "Vector scaling (N=" << N << ", k=" << K << ")\n";
    std::cout << "CPU time: " << cpu_time << " ms\n";
    std::cout << "GPU time: " << gpu_time << " ms\n";
    std::cout << "Correct: " << (ok ? "YES" : "NO") << std::endl;

    cudaFree(d_A);
    cudaFree(d_B);
    delete[] h_A;
    delete[] h_B_cpu;
    delete[] h_B_gpu;

    return 0;
}