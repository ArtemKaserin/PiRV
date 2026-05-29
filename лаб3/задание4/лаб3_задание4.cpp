#include <boost/asio.hpp>
#include <boost/thread.hpp>
#include <iostream>
#include <memory>
#include <vector>
#include <string>
#include <cstdlib>

using boost::asio::ip::tcp;

std::vector<std::string> log_data;
boost::asio::strand<boost::asio::io_context::executor_type>* global_strand = nullptr;

void add_to_log(const std::string& entry) {
    boost::asio::post(*global_strand, [entry]() {
        log_data.push_back(entry);
        std::cout << "[LOG] " << entry << std::endl;
        });
}

unsigned long long factorial(int n) {
    unsigned long long res = 1;
    for (int i = 2; i <= n; ++i) res *= i;
    return res;
}

class Session : public std::enable_shared_from_this<Session> {
public:
    Session(tcp::socket socket, boost::asio::strand<boost::asio::io_context::executor_type>& strand)
        : socket_(std::move(socket)), strand_(strand) {
    }

    void start() {
        do_read();
    }

private:
    void do_read() {
        auto self = shared_from_this();
        socket_.async_read_some(boost::asio::buffer(data_, max_length),
            boost::asio::bind_executor(strand_,
                [this, self](boost::system::error_code ec, std::size_t length) {
                    if (!ec) {
                        std::string msg(data_, length);
                        while (!msg.empty() && (msg.back() == '\n' || msg.back() == '\r')) msg.pop_back();
                        int number = std::atoi(msg.c_str());
                        if (number <= 0) {
                            std::string err = "Invalid number\n";
                            boost::asio::async_write(socket_, boost::asio::buffer(err),
                                boost::asio::bind_executor(strand_,
                                    [self](boost::system::error_code, std::size_t) {}));
                            return;
                        }
                        boost::asio::post(boost::asio::bind_executor(strand_,
                            [this, self, number]() {
                                unsigned long long result = factorial(number);
                                std::string response = "Factorial(" + std::to_string(number) + ") = " + std::to_string(result) + "\n";
                                add_to_log("Computed factorial(" + std::to_string(number) + ") = " + std::to_string(result));
                                boost::asio::async_write(socket_, boost::asio::buffer(response),
                                    boost::asio::bind_executor(strand_,
                                        [self](boost::system::error_code, std::size_t) {}));
                            }));
                    }
                    else {
                        socket_.close();
                    }
                }));
    }

    tcp::socket socket_;
    boost::asio::strand<boost::asio::io_context::executor_type>& strand_;
    enum { max_length = 1024 };
    char data_[max_length];
};

class Server {
public:
    Server(boost::asio::io_context& io, short port, boost::asio::strand<boost::asio::io_context::executor_type>& strand)
        : acceptor_(io, tcp::endpoint(tcp::v4(), port)), strand_(strand) {
        do_accept();
    }

private:
    void do_accept() {
        acceptor_.async_accept([this](boost::system::error_code ec, tcp::socket socket) {
            if (!ec) {
                std::make_shared<Session>(std::move(socket), strand_)->start();
            }
            do_accept();
            });
    }
    tcp::acceptor acceptor_;
    boost::asio::strand<boost::asio::io_context::executor_type>& strand_;
};

int main(int argc, char* argv[]) {
    if (argc != 2) {
        std::cerr << "Usage: server4.exe <thread_pool_size>\n";
        return 1;
    }
    int thread_count = std::atoi(argv[1]);
    if (thread_count <= 0) thread_count = 2;

    try {
        boost::asio::io_context io;
        boost::asio::strand<boost::asio::io_context::executor_type> strand(io.get_executor());
        global_strand = &strand;

        Server s(io, 12344, strand);

        std::cout << "Multithreaded server running on port 12344 with " << thread_count << " threads\n";

        std::vector<boost::thread> threads;
        for (int i = 0; i < thread_count; ++i) {
            threads.emplace_back([&io]() { io.run(); });
        }
        for (auto& t : threads) t.join();
    }
    catch (std::exception& e) {
        std::cerr << "Exception: " << e.what() << std::endl;
    }
    return 0;
}