#include <cuda_runtime.h>
#include <iostream>
#include <random>
#include <chrono>

const int W = 1024;
const int H = 1024;
const int SIZE = W * H;
const unsigned char T = 128;

__global__ void thresholdImage(const unsigned char* d_in, unsigned char* d_out, int size, unsigned char thr) {
    int idx = threadIdx.x + blockIdx.x * blockDim.x;
    if (idx < size) d_out[idx] = (d_in[idx] > thr) ? 255 : 0;
}

void thresholdCPU(const unsigned char* h_in, unsigned char* h_out, int size, unsigned char thr) {
    for (int i = 0; i < size; ++i) h_out[i] = (h_in[i] > thr) ? 255 : 0;
}

int main() {
    std::random_device rd;
    std::mt19937 gen(rd());
    std::uniform_int_distribution<int> dist(0, 255);

    unsigned char* h_img = new unsigned char[SIZE];
    unsigned char* h_thr_cpu = new unsigned char[SIZE];
    unsigned char* h_thr_gpu = new unsigned char[SIZE];
    for (int i = 0; i < SIZE; ++i) h_img[i] = dist(gen);

    auto start = std::chrono::high_resolution_clock::now();
    thresholdCPU(h_img, h_thr_cpu, SIZE, T);
    auto end = std::chrono::high_resolution_clock::now();
    auto cpu_time = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();

    unsigned char* d_img, * d_out;
    cudaMalloc(&d_img, SIZE * sizeof(unsigned char));
    cudaMalloc(&d_out, SIZE * sizeof(unsigned char));
    cudaMemcpy(d_img, h_img, SIZE * sizeof(unsigned char), cudaMemcpyHostToDevice);

    int threads = 256;
    int blocks = (SIZE + threads - 1) / threads;
    start = std::chrono::high_resolution_clock::now();
    thresholdImage << <blocks, threads >> > (d_img, d_out, SIZE, T);
    cudaDeviceSynchronize();
    end = std::chrono::high_resolution_clock::now();
    auto gpu_time = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();

    cudaMemcpy(h_thr_gpu, d_out, SIZE * sizeof(unsigned char), cudaMemcpyDeviceToHost);

    bool ok = true;
    for (int i = 0; i < 1000; ++i) {
        if (h_thr_cpu[i] != h_thr_gpu[i]) { ok = false; break; }
    }

    std::cout << "Image thresholding (" << W << "x" << H << ", thr=" << (int)T << ")\n";
    std::cout << "CPU time: " << cpu_time << " ms\n";
    std::cout << "GPU time: " << gpu_time << " ms\n";
    std::cout << "Correct: " << (ok ? "YES" : "NO") << std::endl;

    cudaFree(d_img);
    cudaFree(d_out);
    delete[] h_img;
    delete[] h_thr_cpu;
    delete[] h_thr_gpu;

    return 0;
}