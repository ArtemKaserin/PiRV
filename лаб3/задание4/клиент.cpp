#include <boost/asio.hpp>
#include <iostream>
#include <string>

using boost::asio::ip::tcp;

int main() {
    try {
        boost::asio::io_context io;
        tcp::socket sock(io);
        tcp::resolver resolver(io);
        boost::asio::connect(sock, resolver.resolve("127.0.0.1", "12344"));

        std::cout << "Enter number: ";
        std::string cmd;
        std::getline(std::cin, cmd);
        cmd += "\n";
        boost::asio::write(sock, boost::asio::buffer(cmd));

        char buf[256];
        size_t len = sock.read_some(boost::asio::buffer(buf));
        std::cout.write(buf, len);
    }
    catch (std::exception& e) {
        std::cerr << "Client error: " << e.what() << std::endl;
    }
    return 0;
}