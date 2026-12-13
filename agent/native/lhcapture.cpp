// Capture d'écran par la carte graphique (DXGI Desktop Duplication) et
// compression JPEG (WIC) pour l'agent L House. Beaucoup moins coûteuse que
// GDI, surtout pendant un jeu. L'agent la charge si elle est présente, et
// revient à GDI sinon.
//
// Compilation : cl /O2 /LD /EHsc lhcapture.cpp d3d11.lib dxgi.lib
//               windowscodecs.lib ole32.lib oleaut32.lib /Fe:lhcapture.dll

#define NOMINMAX
#include <windows.h>
#include <objbase.h>
#include <oleauto.h>
#include <d3d11.h>
#include <dxgi1_2.h>
#include <wincodec.h>
#include <wrl/client.h>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <vector>

using Microsoft::WRL::ComPtr;

namespace {

struct Output {
  ComPtr<ID3D11Device> device;
  ComPtr<ID3D11DeviceContext> context;
  ComPtr<IDXGIOutputDuplication> dup;
  ComPtr<ID3D11Texture2D> staging;
  RECT desk{};               // position sur le bureau (déjà tournée)
  DXGI_MODE_ROTATION rotation = DXGI_MODE_ROTATION_IDENTITY;
  UINT texW = 0, texH = 0;   // taille de l'image fournie (non tournée)
  std::vector<uint8_t> last; // dernière image BGRA (texW x texH)
  bool hasLast = false;
};

std::vector<Output> g_outputs;
bool g_ready = false;
ComPtr<IWICImagingFactory> g_wic;

void Reset() {
  g_outputs.clear();
  g_ready = false;
}

bool Init() {
  Reset();
  ComPtr<IDXGIFactory1> factory;
  if (FAILED(CreateDXGIFactory1(IID_PPV_ARGS(&factory)))) return false;
  ComPtr<IDXGIAdapter1> adapter;
  for (UINT a = 0; factory->EnumAdapters1(a, &adapter) != DXGI_ERROR_NOT_FOUND;
       ++a) {
    ComPtr<IDXGIOutput> output;
    for (UINT o = 0; adapter->EnumOutputs(o, &output) != DXGI_ERROR_NOT_FOUND;
         ++o) {
      DXGI_OUTPUT_DESC desc;
      if (FAILED(output->GetDesc(&desc)) || !desc.AttachedToDesktop) continue;
      ComPtr<IDXGIOutput1> output1;
      if (FAILED(output.As(&output1))) continue;
      Output out;
      D3D_FEATURE_LEVEL level;
      if (FAILED(D3D11CreateDevice(adapter.Get(), D3D_DRIVER_TYPE_UNKNOWN,
                                   nullptr, 0, nullptr, 0, D3D11_SDK_VERSION,
                                   &out.device, &level, &out.context))) {
        continue;
      }
      if (FAILED(output1->DuplicateOutput(out.device.Get(), &out.dup))) {
        continue;
      }
      out.desk = desc.DesktopCoordinates;
      out.rotation = desc.Rotation;
      g_outputs.push_back(std::move(out));
    }
  }
  g_ready = !g_outputs.empty();
  return g_ready;
}

Output* Find(int x, int y, int w, int h) {
  const int cx = x + w / 2, cy = y + h / 2;
  for (auto& o : g_outputs) {
    if (cx >= o.desk.left && cx < o.desk.right && cy >= o.desk.top &&
        cy < o.desk.bottom) {
      return &o;
    }
  }
  return nullptr;
}

// Nouvelle image si l'écran a changé ; sinon garde la précédente.
// 0 : image disponible ; -1 : à réinitialiser ; -2 : pas encore d'image.
int Grab(Output& o) {
  DXGI_OUTDUPL_FRAME_INFO info;
  ComPtr<IDXGIResource> resource;
  HRESULT hr = o.dup->AcquireNextFrame(50, &info, &resource);
  if (hr == DXGI_ERROR_WAIT_TIMEOUT) return o.hasLast ? 0 : -2;
  if (FAILED(hr)) return -1;
  int result = 0;
  ComPtr<ID3D11Texture2D> tex;
  if (info.LastPresentTime.QuadPart == 0 && o.hasLast) {
    // Seul le curseur a bougé : l'image n'a pas changé.
  } else if (SUCCEEDED(resource.As(&tex))) {
    D3D11_TEXTURE2D_DESC d;
    tex->GetDesc(&d);
    if (!o.staging || d.Width != o.texW || d.Height != o.texH) {
      D3D11_TEXTURE2D_DESC s = d;
      s.Usage = D3D11_USAGE_STAGING;
      s.BindFlags = 0;
      s.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
      s.MiscFlags = 0;
      s.MipLevels = 1;
      s.ArraySize = 1;
      s.SampleDesc.Count = 1;
      s.SampleDesc.Quality = 0;
      o.staging.Reset();
      if (FAILED(o.device->CreateTexture2D(&s, nullptr, &o.staging))) {
        o.dup->ReleaseFrame();
        return -1;
      }
      o.texW = d.Width;
      o.texH = d.Height;
    }
    o.context->CopyResource(o.staging.Get(), tex.Get());
    D3D11_MAPPED_SUBRESOURCE map;
    if (SUCCEEDED(o.context->Map(o.staging.Get(), 0, D3D11_MAP_READ, 0, &map))) {
      o.last.resize(static_cast<size_t>(o.texW) * o.texH * 4);
      for (UINT row = 0; row < o.texH; ++row) {
        memcpy(&o.last[static_cast<size_t>(row) * o.texW * 4],
               static_cast<uint8_t*>(map.pData) + static_cast<size_t>(row) * map.RowPitch,
               static_cast<size_t>(o.texW) * 4);
      }
      o.context->Unmap(o.staging.Get(), 0);
      o.hasLast = true;
    } else {
      result = o.hasLast ? 0 : -2;
    }
  } else {
    result = o.hasLast ? 0 : -2;
  }
  o.dup->ReleaseFrame();
  return result;
}

// Réduit (et remet droit un écran tourné) vers une image BGR 24 bits.
void Scale(const Output& o, int outW, int outH, std::vector<uint8_t>& bgr,
           UINT& stride) {
  const int logW = o.desk.right - o.desk.left;
  const int logH = o.desk.bottom - o.desk.top;
  stride = (static_cast<UINT>(outW) * 3 + 3) & ~3u;
  bgr.assign(static_cast<size_t>(stride) * outH, 0);
  for (int y = 0; y < outH; ++y) {
    const int ly = std::min(logH - 1, static_cast<int>((y + 0.5) * logH / outH));
    uint8_t* dst = &bgr[static_cast<size_t>(y) * stride];
    for (int x = 0; x < outW; ++x) {
      const int lx = std::min(logW - 1, static_cast<int>((x + 0.5) * logW / outW));
      int sx = lx, sy = ly;  // coordonnées dans l'image non tournée
      switch (o.rotation) {
        case DXGI_MODE_ROTATION_ROTATE90:
          sx = ly;
          sy = static_cast<int>(o.texH) - 1 - lx;
          break;
        case DXGI_MODE_ROTATION_ROTATE180:
          sx = static_cast<int>(o.texW) - 1 - lx;
          sy = static_cast<int>(o.texH) - 1 - ly;
          break;
        case DXGI_MODE_ROTATION_ROTATE270:
          sx = static_cast<int>(o.texW) - 1 - ly;
          sy = lx;
          break;
        default:
          break;
      }
      sx = std::clamp(sx, 0, static_cast<int>(o.texW) - 1);
      sy = std::clamp(sy, 0, static_cast<int>(o.texH) - 1);
      const uint8_t* p = &o.last[(static_cast<size_t>(sy) * o.texW + sx) * 4];
      dst[x * 3] = p[0];
      dst[x * 3 + 1] = p[1];
      dst[x * 3 + 2] = p[2];
    }
  }
}

int Encode(const std::vector<uint8_t>& bgr, UINT stride, int w, int h,
           int quality, unsigned char** out, int* outLen) {
  if (!g_wic && FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                                        CLSCTX_INPROC_SERVER,
                                        IID_PPV_ARGS(&g_wic)))) {
    return -3;
  }
  ComPtr<IStream> stream;
  if (FAILED(CreateStreamOnHGlobal(nullptr, TRUE, &stream))) return -3;
  ComPtr<IWICBitmapEncoder> encoder;
  if (FAILED(g_wic->CreateEncoder(GUID_ContainerFormatJpeg, nullptr, &encoder)) ||
      FAILED(encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache))) {
    return -3;
  }
  ComPtr<IWICBitmapFrameEncode> frame;
  ComPtr<IPropertyBag2> props;
  if (FAILED(encoder->CreateNewFrame(&frame, &props))) return -3;
  PROPBAG2 opt{};
  opt.pstrName = const_cast<LPOLESTR>(L"ImageQuality");
  VARIANT v;
  VariantInit(&v);
  v.vt = VT_R4;
  v.fltVal = std::clamp(quality, 10, 100) / 100.0f;
  props->Write(1, &opt, &v);
  if (FAILED(frame->Initialize(props.Get())) ||
      FAILED(frame->SetSize(w, h))) {
    return -3;
  }
  WICPixelFormatGUID fmt = GUID_WICPixelFormat24bppBGR;
  if (FAILED(frame->SetPixelFormat(&fmt)) ||
      !IsEqualGUID(fmt, GUID_WICPixelFormat24bppBGR) ||
      FAILED(frame->WritePixels(h, stride, static_cast<UINT>(bgr.size()),
                                const_cast<BYTE*>(bgr.data()))) ||
      FAILED(frame->Commit()) || FAILED(encoder->Commit())) {
    return -3;
  }
  HGLOBAL mem;
  if (FAILED(GetHGlobalFromStream(stream.Get(), &mem))) return -3;
  STATSTG st;
  if (FAILED(stream->Stat(&st, STATFLAG_NONAME))) return -3;
  const size_t size = static_cast<size_t>(st.cbSize.QuadPart);
  void* src = GlobalLock(mem);
  if (!src) return -3;
  *out = static_cast<unsigned char*>(CoTaskMemAlloc(size));
  if (*out) memcpy(*out, src, size);
  GlobalUnlock(mem);
  if (!*out) return -3;
  *outLen = static_cast<int>(size);
  return 0;
}

}  // namespace

// Capture la zone (x, y, w, h) du bureau, réduite à outW de large, en JPEG.
// 0 : ok (*out à libérer avec lh_free) ; < 0 : indisponible pour cette image.
extern "C" __declspec(dllexport) int lh_capture(int x, int y, int w, int h,
                                                int outW, int quality,
                                                unsigned char** out,
                                                int* outLen) {
  CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  *out = nullptr;
  *outLen = 0;
  if (w <= 0 || h <= 0) return -4;
  for (int attempt = 0; attempt < 2; ++attempt) {
    if (!g_ready && !Init()) return -1;
    Output* o = Find(x, y, w, h);
    if (!o) {
      Reset();  // écrans changés depuis la dernière fois
      continue;
    }
    // Écran tourné (24" en portrait) : l'agent garde la capture GDI pour
    // lui, qui le rend déjà dans le bon sens.
    if (o->rotation != DXGI_MODE_ROTATION_IDENTITY &&
        o->rotation != DXGI_MODE_ROTATION_UNSPECIFIED) {
      return -5;
    }
    const int r = Grab(*o);
    if (r == -1) {
      Reset();  // mode d'affichage changé, verrouillage…
      continue;
    }
    if (r != 0) return r;
    const int ow = std::clamp(outW, 64, w);
    const int oh = std::max(1, static_cast<int>(static_cast<long long>(h) * ow / w));
    std::vector<uint8_t> bgr;
    UINT stride;
    Scale(*o, ow, oh, bgr, stride);
    return Encode(bgr, stride, ow, oh, quality, out, outLen);
  }
  return -1;
}

extern "C" __declspec(dllexport) void lh_free(unsigned char* p) {
  CoTaskMemFree(p);
}
