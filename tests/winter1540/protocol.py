"""Run from the repo root. Exercise production packet writers and task arithmetic without a DB."""
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path


def block(path, start, end):
    source = Path(path).read_text()
    i = source.index(start)
    return source[i:source.index(end, i)]


wheel = 'src/creatures/players/components/wheel/player_wheel.'
gem = block(wheel+'hpp', 'struct PlayerWheelGem {', 'void save(') + '};'
index = block(wheel+'cpp', 'uint16_t PlayerWheel::getGemIndex', 'void PlayerWheel::destroyGem')
packet = block(wheel+'cpp', 'void PlayerWheel::addGems(', 'void PlayerWheel::addGradeModifiers')
packet = re.sub(r'^.*g_logger.*$', '', packet + index, flags=re.M)
source = """
#include <algorithm>
#include <array>
#include <cassert>
#include <cstdint>
#include <string>
#include <vector>
#include "src/enums/player_wheel.hpp"
using namespace std;
""" + gem + """
struct NetworkMessage {
    vector<uint8_t> bytes;
    void addByte(uint8_t v) { bytes.push_back(v); }
    template<typename T> void add(T v) {
        for (size_t i=0; i<sizeof(T); i++) addByte(v >> (8*i));
    }
};
struct PlayerWheel {
    array<PlayerWheelGem,8> m_activeGems{};
    vector<PlayerWheelGem> m_revealedGems;
    void addGems(NetworkMessage&) const;
    uint16_t getGemIndex(const string&) const;
};
""" + packet + """
int main() {
    PlayerWheel w;
    for (int i=0; i<=300; ++i) {
        PlayerWheelGem g;
        g.uuid=to_string(i);
        g.quality=static_cast<WheelGemQuality_t>(i%3);
        w.m_revealedGems.push_back(g);
    }
    for (int mask=0; mask<256; ++mask) {
        w.m_activeGems={};
        const int ids[]={0,1,2,300,299,298,296,293};
        for (int i=0; i<8; ++i)
            if (mask & (128>>i)) w.m_activeGems[i]=w.m_revealedGems[ids[i]];
        NetworkMessage msg;
        w.addGems(msg);
        size_t pos=0;
        auto byte=[&](){return msg.bytes.at(pos++);};
        auto word=[&](){int low=byte();return low+256*byte();};
        assert(byte()==mask);
        for (int i=0; i<8; ++i) if (mask & (128>>i)) assert(word()==ids[i]);
        assert(word()==301);
        for (int i=0; i<=300; ++i) {
            assert(word()==i && byte()==0 && byte()==i%3);
            pos+=1+i%3;
        }
        assert(pos==msg.bytes.size());
    }
}
"""
with tempfile.TemporaryDirectory() as temp:
    exe = Path(temp)/'test'
    subprocess.run(['g++', '-std=c++20', '-I.', '-x', 'c++', '-', '-o', str(exe)], input=source, text=True, check=True)
    subprocess.run([str(exe)], check=True)
print("OK: 256 vessel masks, 301 gem IDs")
