// A gRPC server for the tests, on port 8771, and with encryption that nobody trusts on 8772. Run it with `go run .` here.
// With `old`, it only describes itself in the older way, and with `mute` not at all.
package main

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"io"
	"log"
	"math/big"
	"net"
	"os"
	"strings"
	"time"

	"github.com/bufbuild/protocompile"
	"google.golang.org/grpc"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/credentials"
	"google.golang.org/grpc/metadata"
	"google.golang.org/grpc/reflection"
	v1 "google.golang.org/grpc/reflection/grpc_reflection_v1"
	"google.golang.org/grpc/status"
	"google.golang.org/protobuf/encoding/protojson"
	"google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/reflect/protoregistry"
	"google.golang.org/protobuf/types/dynamicpb"
)

func check(err error) {
	if err != nil {
		log.Fatal(err)
	}
}

func main() {
	files, err := (&protocompile.Compiler{Resolver: &protocompile.SourceResolver{}}).Compile(context.Background(), "part.proto", "shop.proto")
	check(err)
	for _, f := range files {
		check(protoregistry.GlobalFiles.RegisterFile(f))
	}
	service := files[1].Services().Get(0)
	message := func(name string) *dynamicpb.Message {
		return dynamicpb.NewMessage(files[1].Messages().ByName(protoreflect.Name(name)))
	}
	number := func(n int32) *dynamicpb.Message {
		m := message("Number")
		m.Set(m.Descriptor().Fields().ByName("n"), protoreflect.ValueOfInt32(n))
		return m
	}
	of := func(m *dynamicpb.Message, name string) protoreflect.Value {
		return m.Get(m.Descriptor().Fields().ByName(protoreflect.Name(name)))
	}
	one := func(name, takes string, do func(*dynamicpb.Message) (any, error)) grpc.MethodDesc {
		return grpc.MethodDesc{MethodName: name, Handler: func(_ any, _ context.Context, read func(any) error, _ grpc.UnaryServerInterceptor) (any, error) {
			in := message(takes)
			if err := read(in); err != nil {
				return nil, err
			}
			return do(in)
		}}
	}
	desc := &grpc.ServiceDesc{ServiceName: string(service.FullName()), Metadata: "shop.proto", HandlerType: (*any)(nil), Methods: []grpc.MethodDesc{
		one("Echo", "All", func(in *dynamicpb.Message) (any, error) {
			text, err := protojson.Marshal(in)
			out := message("Echoed")
			out.Set(out.Descriptor().Fields().ByName("all"), protoreflect.ValueOfMessage(in))
			out.Set(out.Descriptor().Fields().ByName("json"), protoreflect.ValueOfString(string(text)))
			return out, err
		}),
		one("Fail", "Number", func(in *dynamicpb.Message) (any, error) {
			return nil, status.Error(codes.Code(of(in, "n").Int()), "no order, 100% sure: é")
		}),
	}, Streams: []grpc.StreamDesc{
		{StreamName: "Count", ServerStreams: true, Handler: func(_ any, s grpc.ServerStream) error {
			in := message("Number")
			if err := s.RecvMsg(in); err != nil {
				return err
			}
			// Without an end, it goes on until it is stopped.
			for i := int32(1); of(in, "n").Int() == 0 || int64(i) <= of(in, "n").Int(); i++ {
				if err := s.SendMsg(number(i)); err != nil {
					return err
				}
				if of(in, "n").Int() == 0 {
					select {
					case <-time.After(50 * time.Millisecond):
					case <-s.Context().Done():
						return nil
					}
				}
			}
			return nil
		}},
		{StreamName: "Add", ClientStreams: true, Handler: func(_ any, s grpc.ServerStream) error {
			sum := int32(0)
			for {
				in := message("Number")
				if err := s.RecvMsg(in); err == io.EOF {
					return s.SendMsg(number(sum))
				} else if err != nil {
					return err
				}
				sum += int32(of(in, "n").Int())
			}
		}},
		{StreamName: "Chat", ServerStreams: true, ClientStreams: true, Handler: func(_ any, s grpc.ServerStream) error {
			for {
				in := message("Text")
				if err := s.RecvMsg(in); err == io.EOF {
					return nil
				} else if err != nil {
					return err
				}
				fields := in.Descriptor().Fields()
				text := of(in, "text").String()
				if text == "big" {
					text = strings.Repeat("0123456789", 300_000)
				}
				in.Set(fields.ByName("text"), protoreflect.ValueOfString("got "+text))
				if text == "heads" {
					md, _ := metadata.FromIncomingContext(s.Context())
					for name, values := range md {
						in.Mutable(fields.ByName("heads")).Map().Set(protoreflect.ValueOfString(name).MapKey(), protoreflect.ValueOfString(strings.Join(values, ",")))
					}
				}
				if err := s.SendMsg(in); err != nil {
					return err
				}
			}
		}},
	}}

	how := ""
	if len(os.Args) > 1 {
		how = os.Args[1]
	}
	serve := func(at string, options ...grpc.ServerOption) {
		line, err := net.Listen("tcp", at)
		check(err)
		g := grpc.NewServer(options...)
		g.RegisterService(desc, nil)
		switch how {
		case "old":
			// Both ways have the same messages.
			older := v1.ServerReflection_ServiceDesc
			older.ServiceName = "grpc.reflection.v1alpha.ServerReflection"
			g.RegisterService(&older, reflection.NewServerV1(reflection.ServerOptions{Services: g}))
		case "mute":
		default:
			reflection.Register(g)
		}
		check(g.Serve(line))
	}
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	check(err)
	about := &x509.Certificate{SerialNumber: big.NewInt(1), Subject: pkix.Name{CommonName: "localhost"}, DNSNames: []string{"localhost"}, NotBefore: time.Now().Add(-time.Hour), NotAfter: time.Now().Add(time.Hour)}
	cert, err := x509.CreateCertificate(rand.Reader, about, about, &key.PublicKey, key)
	check(err)
	first, second := "127.0.0.1:8771", "127.0.0.1:8772"
	if how != "" {
		first, second = map[string]string{"old": "127.0.0.1:8773", "mute": "127.0.0.1:8774"}[how], "127.0.0.1:0"
	}
	go serve(second, grpc.Creds(credentials.NewServerTLSFromCert(&tls.Certificate{Certificate: [][]byte{cert}, PrivateKey: key})))
	log.Print("ready on ", first)
	serve(first)
}
