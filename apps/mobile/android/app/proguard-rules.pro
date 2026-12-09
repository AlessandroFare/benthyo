# R8 rules for the release build.
#
# Flutter's embedding and every plugin in this app publish consumer rules, so
# no broad keeps are needed here. Add a keep only when a release crash names a
# class or resource that R8 stripped.
